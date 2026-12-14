import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/color_contrast_issues.dart';
import 'package:fide/models/dart_analysis.dart';
import 'package:fide/models/dead_package_issues.dart';
import 'package:fide/models/dead_parameter_issues.dart';
import 'package:fide/models/dead_parameter_report.dart';
import 'package:fide/models/health_indicators.dart';
import 'package:fide/models/project_overview.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issues.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/untranslated_locales.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_analysis_provider.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/quick_fix_runner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// The center panel's overview of the current project, or null without
/// one; re-analyzed once saves pause, the next time it is shown, one
/// analysis at a time.
final projectOverviewProvider = projectAnalysisProvider<ProjectOverview>((
  ref,
  projectPath,
) {
  final service = ref.watch(projectOverviewServiceProvider);
  return () => service.load(projectPath);
});

/// Hands the overview's fCheck analysis, made with fCheck's default
/// settings, to the quick fixes and the AI reviews, so they analyze the
/// project again only when a file changed since: after the editor or a
/// fix saved one, the overview analyzing it again is awaited; when one
/// changed on disk, or the folder isn't the open project, there is none.
final savedCodeMetricsProvider = Provider<LatestCodeMetrics>(
  (ref) => (projectPath) async {
    if (ref.read(currentProjectPathProvider) != projectPath) return null;
    final ProjectOverview? overview;
    try {
      overview = await ref.read(projectOverviewProvider.future);
    } on Object {
      return null;
    }
    if (overview == null) return null;
    return await _changedSince(
          ref.read(projectFileWalkerProvider),
          projectPath,
          overview.analyzedFrom,
        )
        ? null
        : overview.code;
  },
);

/// Whether a file of the project at [projectPath], as [walker] lists
/// them, changed after [time].
Future<bool> _changedSince(
  ProjectFileWalker walker,
  String projectPath,
  DateTime time,
) async {
  try {
    await for (final entity in walker.entities(projectPath)) {
      if ((await entity.stat()).modified.isAfter(time)) return true;
    }
    return false;
  } on FileSystemException {
    return true;
  }
}

/// What `dart analyze` finds in the current project, or null without
/// one; run again once saves pause, the next time it is read, stopping
/// the run a newer save made stale.
final dartAnalysisProvider = projectAnalysisProvider<DartAnalysis>((
  ref,
  projectPath,
) {
  final analyzer = ref.watch(dartAnalyzerProvider);
  final stop = runSuperseded(ref);
  return () => analyzer.analyze(projectPath, stop: stop);
});

/// The `dart analyze` run whose output the Info panel cleared, hidden
/// there until the next run; null when none is. The run itself stays, as
/// the health checks read it.
final clearedDartAnalysisProvider = settableProvider<DartAnalysis?>(
  (_) => null,
);

/// The open project's health checks, or null without one; run again once
/// saves pause, one run at a time.
final healthIndicatorsProvider = projectAnalysisProvider<HealthIndicators>((
  ref,
  projectPath,
) {
  final checker = ref.watch(healthCheckerProvider);
  return () => checker.check(projectPath);
});

/// What the color contrast analyzer finds in the current project, or null
/// without one; run again once saves pause, one run at a time, off the UI
/// thread.
final colorContrastProvider = isolatedAnalysisProvider(
  colorContrastAnalyzerProvider,
  (analyzer, projectPath) => analyzer.analyze(projectPath),
);

/// The parameters of the current project's code every call gives the
/// same value, or null without a project; resolved again once saves pause,
/// one run at a time, off the UI thread.
final deadParametersProvider = projectAnalysisProvider<DeadParameterReport>((
  ref,
  projectPath,
) {
  final analyzer = ref.watch(deadParameterAnalyzerProvider);
  return () async =>
      analyzer.analyze(projectPath, await requireDartSdkPath(ref));
});

/// The spelling of the current project's Dart code, or null without a
/// project: its words no known word matches, run again once saves pause,
/// one run at a time, off the UI thread.
final spellingProvider = isolatedAnalysisProvider(
  spellingAnalyzerProvider,
  (analyzer, projectPath) => analyzer.analyze(projectPath),
);

/// The open project's quality: fCheck's score less what `dart analyze`'s
/// diagnostics, the colors below WCAG 2 level AA, the packages at risk
/// (discontinued, retracted or under a security advisory) and the weak
/// ones (stale or short of pub points) cost, over the issues of fCheck,
/// `dart analyze` (errors first), the color contrast analyzer, the
/// packages and the health checks; null until fCheck has analyzed the
/// project. The others add their issues once they are done.
final projectQualityProvider = Provider<ProjectQuality?>((ref) {
  final projectPath = ref.watch(currentProjectPathProvider);
  final code = ref.watch(projectOverviewProvider).value?.code;
  if (projectPath == null || code == null) return null;
  final dart = ref.watch(dartAnalysisProvider);
  final colors = ref.watch(colorContrastProvider);
  // Offline, the packages can't be checked: no issue, nothing deducted,
  // as the Packages card already tells
  final risks = ref.watch(packageRisksProvider);
  final deduction =
      (dart.hasError ? 0 : dart.value?.deduction ?? 0) +
      (colors.hasError ? 0 : colors.value?.deduction ?? 0) +
      (risks.hasError ? 0 : risks.value?.deduction ?? 0);
  return ProjectQuality(
    score: (code.complianceScore - deduction).clamp(0, AppMetric.maxScore),
    issues: [
      // A failed run keeps the last one's value: show the failure alone
      if (dart.error case final error?)
        _didNotRun(DartAnalysis.title, error)
      else
        ...?dart.value?.issues,
      ...code.qualityIssues,
      if (colors.error case final error?)
        _didNotRun(ColorContrastIssues.title, error)
      else
        ?colors.value?.issue(projectPath),
      if (!risks.hasError) ...?risks.value?.issues(projectPath),
      ?ref.watch(deadPackagesProvider).value?.issue(projectPath),
      ?ref.watch(deadParametersProvider).value?.issue(projectPath),
      ...?ref.watch(healthIndicatorsProvider).value?.issues(projectPath),
    ],
  );
});

/// The issue telling that the analysis [title] failed with [error].
QualityIssue _didNotRun(String title, Object error) => QualityIssue(
  label: '$title did not run',
  tone: StatusTone.info,
  guidance: ReadableError.describe(error),
);

/// The analyses the open project's quality is made of: fCheck's overview,
/// `dart analyze`, the color contrast analyzer, the packages at risk, the
/// dead packages, the dead parameters and the health checks.
final List<FutureProvider<Object?>> _qualitySources = [
  projectOverviewProvider,
  dartAnalysisProvider,
  colorContrastProvider,
  packageRisksProvider,
  deadPackagesProvider,
  deadParametersProvider,
  healthIndicatorsProvider,
];

/// Whether one of the analyses of the open project's quality runs, so the
/// quality is about to change; false for one nothing else created yet,
/// as the Info tab's ring must never start the work it shows.
final projectQualityBusyProvider = followAnyLoading(_qualitySources);

/// Invalidates a provider, as `Ref.invalidate` and `WidgetRef.invalidate`
/// do.
typedef ProviderInvalidate = void Function(ProviderOrFamily provider);

/// Runs every analysis of the open project's quality again, from a widget
/// or a provider passing its `ref.invalidate`, checking the packages on
/// pub.dev again too.
void refreshProjectQuality(ProviderInvalidate invalidate) {
  invalidate(packageUpdatesProvider);
  for (final source in _qualitySources) {
    invalidate(source);
  }
}

/// Every issue of the open project's quality, as the editor marks them in
/// its files, or null until fCheck has analyzed it; listening to it
/// re-analyzes after each save.
final qualityIssuesProvider = Provider<List<QualityIssue>?>(
  (ref) => ref.watch(projectQualityProvider)?.issues,
);

/// The open project's hardcoded-string and localization issues, or null
/// until the overview is analyzed.
final stringIssuesProvider = Provider<List<QualityIssue>?>(
  (ref) => ref.watch(projectOverviewProvider).value?.code.stringIssues,
);

/// The locales fCheck finds each ARB key of the open project untranslated
/// in, by key, as Translate with AI translates them
/// ([untranslatedLocalesByKey]); null until the overview is analyzed and
/// while it is analyzed again, as a key may have been added or translated
/// since.
final untranslatedLocalesProvider = Provider<Map<String, Set<String>>?>((ref) {
  final overview = ref.watch(projectOverviewProvider);
  final metrics = overview.isLoading ? null : overview.value?.code;
  return metrics == null ? null : untranslatedLocalesByKey(metrics);
});

/// The open project's string findings, flagged on the Localize tab; an
/// issue without listed findings counts once. Read through [follow], so
/// counting them never starts the overview's analysis.
final stringIssueCountProvider = follow(
  projectOverviewProvider,
  (AsyncValue<ProjectOverview?> overview) =>
      (overview.value?.code.stringIssues ?? const <QualityIssue>[]).fold(
        0,
        (sum, issue) => sum + math.max(issue.findings.length, 1),
      ),
  none: 0,
);

/// The distinct words the Spelling check doesn't know, the Spelling sub
/// tab's count; 0 until checked. Read through [follow], so counting them
/// never starts the check.
final spellingCountProvider = follow(
  spellingProvider,
  (AsyncValue<SpellingReport?> spelling) =>
      spelling.value?.misspelled.length ?? 0,
  none: 0,
);

/// The Strings tab's badge: the counts of its Localization and Spelling
/// sub tabs summed, as the Analyzer tab sums its reviews'.
final stringsTabCountProvider = Provider<int>(
  (ref) =>
      ref.watch(stringIssueCountProvider) + ref.watch(spellingCountProvider),
);
