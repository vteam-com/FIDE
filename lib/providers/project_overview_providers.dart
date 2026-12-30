import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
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
import 'package:fide/models/quality_issue_index.dart';
import 'package:fide/models/quality_issues.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/untranslated_locales.dart';
import 'package:fide/providers/dart_analysis_run.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/project_analysis_provider.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/providers/saves_paused.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/settable.dart';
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

/// The open project's fCheck metrics from its overview, or null until it
/// is analyzed: the same metrics while it is analyzed again, so what is
/// worked out of them is worked out again only once the new ones are in.
final ProviderListenable<fcheck.ProjectMetrics?> overviewCodeProvider =
    projectOverviewProvider.select((overview) => overview.value?.code);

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
    return await ref
            .read(projectFileWalkerProvider)
            .changedSince(projectPath, overview.analyzedFrom)
        ? null
        : overview.code;
  },
);

/// What `dart analyze` finds in the current project, or null without
/// one; run again once saves pause, the next time it is read, stopping
/// the run a newer save made stale; read from the Dart language server
/// instead when it can stand in for it ([dartAnalysisRun]).
final dartAnalysisProvider = projectAnalysisProvider<DartAnalysis>(
  dartAnalysisRun,
);

/// The `dart analyze` run whose output the Info panel cleared, hidden
/// there until the next run; null when none is. The run itself stays, as
/// the health checks read it.
final clearedDartAnalysisProvider = settableProvider<DartAnalysis?>(
  (_) => null,
);

/// The open project's health checks, or null without one; run again once
/// saves of files other than Dart source pause (pubspec.yaml, an asset:
/// a code edit changes none of them) and once files added, moved or
/// deleted pause, one run at a time.
final healthIndicatorsProvider = projectAnalysisProvider<HealthIndicators>((
  ref,
  projectPath,
) {
  whenSavesPause(
    ref,
    ref.invalidateSelf,
    revisions: [projectTreeRevisionProvider],
  );
  final checker = ref.watch(healthCheckerProvider);
  return () => checker.check(projectPath);
}, revision: savedAssetsRevisionProvider);

/// What the color contrast analyzer finds in the current project, or null
/// without one; run again once saves pause, one run at a time, off the UI
/// thread.
final colorContrastProvider = isolatedAnalysisProvider(
  colorContrastAnalyzerProvider,
  (analyzer, projectPath) => analyzer.analyze(projectPath),
);

/// The parameters of the current project's code every call gives the
/// same value, or null without a project; run again once saves pause, one
/// run at a time, off the UI thread, over the code the open project's
/// [referenceFinderProvider] keeps resolved, so a run resolves only what
/// the saves changed.
final deadParametersProvider = projectAnalysisProvider<DeadParameterReport>((
  ref,
  projectPath,
) {
  final analyzer = ref.watch(deadParameterAnalyzerProvider);
  final runner = ref.watch(referenceFinderProvider);
  return () => analyzer.analyze(projectPath, runner!);
});

/// The spelling of the current project's Dart code, or null without a
/// project: its words no known word matches, run again once saves pause,
/// one run at a time, off the UI thread, in an isolate keeping the known
/// words from one run to the next.
final spellingProvider = projectAnalysisProvider<SpellingReport>((
  ref,
  projectPath,
) {
  final analyzer = ref.watch(spellingAnalyzerProvider);
  return () => analyzer.analyzeOffThread(projectPath);
});

/// The open project's quality: fCheck's score less what `dart analyze`'s
/// diagnostics, the colors below WCAG 2 level AA, the packages at risk
/// (discontinued, retracted or under a security advisory) and the weak
/// ones (stale or short of pub points) cost, over the issues of fCheck,
/// `dart analyze` (errors first), the color contrast analyzer, the
/// packages and the health checks; null until fCheck has analyzed the
/// project. The others add their issues once they are done.
final projectQualityProvider = Provider<ProjectQuality?>((ref) {
  final projectPath = ref.watch(currentProjectPathProvider);
  final code = ref.watch(overviewCodeProvider);
  if (projectPath == null || code == null) return null;
  // Each source's result alone, not whether it runs again, which
  // projectQualityBusyProvider tells: a run starting changes nothing here
  final dart = ref.watch(dartAnalysisProvider.select(_settled));
  final colors = ref.watch(colorContrastProvider.select(_settled));
  // Offline, the packages can't be checked: no issue, nothing deducted,
  // as the Packages card already tells
  final risks = ref.watch(packageRisksProvider.select(_settled));
  final deduction =
      (dart.error == null ? dart.value?.deduction ?? 0 : 0) +
      (colors.error == null ? colors.value?.deduction ?? 0 : 0) +
      (risks.error == null ? risks.value?.deduction ?? 0 : 0);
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
      if (risks.error == null) ...?risks.value?.issues(projectPath),
      ?ref.watch(lastValueOf(deadPackagesProvider))?.issue(projectPath),
      ?ref.watch(lastValueOf(deadParametersProvider))?.issue(projectPath),
      ...?ref.watch(lastValueOf(healthIndicatorsProvider))?.issues(projectPath),
    ],
  );
});

/// [source]'s last value, or null until it has one: a run starting, or
/// ending on the same value, notifies nothing, so what is worked out of
/// the value is worked out again only for a new one.
ProviderListenable<T?> lastValueOf<T>(FutureProvider<T?> source) =>
    source.select((state) => state.value);

/// [state]'s last result: its value and the error of its last run, null
/// when it ran fine; not whether it runs again.
_Settled<T> _settled<T>(AsyncValue<T> state) =>
    (value: state.value, error: state.error);

/// An analysis' last value and its last run's error, as [_settled] reads
/// them: a record, so two equal results compare equal.
typedef _Settled<T> = ({T? value, Object? error});

/// The issue telling that the analysis [title] failed with [error].
QualityIssue _didNotRun(String title, Object error) => QualityIssue(
  label: QualityStrings.titleDidNotRun(title),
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
  // Refreshed, `dart analyze` runs rather than the language server
  invalidate(dartAnalyzeCheckpointProvider);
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

/// [qualityIssuesProvider]'s issues by file and line, worked out once per
/// quality: the editor marks a file's findings, and its light bulb and
/// the Info tab tell a line's, with a lookup.
final qualityIssueIndexProvider = Provider<QualityIssueIndex>((ref) {
  final issues = ref.watch(qualityIssuesProvider);
  return issues == null ? QualityIssueIndex.empty : QualityIssueIndex(issues);
});

/// The issues found at [place], its path absolute, each holding only its
/// findings there: a lookup in [qualityIssueIndexProvider], heard of again
/// only once they change.
ProviderListenable<List<QualityIssue>> issuesAtPlace(SourceLocation place) =>
    qualityIssueIndexProvider.select(
      (index) => index.issuesAt(place.path, place.line),
    );

/// The open project's hardcoded-string and localization issues, or null
/// until the overview is analyzed.
final stringIssuesProvider = Provider<List<QualityIssue>?>(
  (ref) => ref.watch(overviewCodeProvider)?.stringIssues,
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
  (AsyncValue<ProjectOverview?> overview) => QualityIssue.countedFindings(
    overview.value?.code.stringIssues ?? const <QualityIssue>[],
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

/// The findings of the string issues needing attention, those the
/// overview's Worth a look lists; 0 until analyzed, never starting it.
final _stringAttentionCountProvider = follow(
  projectOverviewProvider,
  (AsyncValue<ProjectOverview?> overview) => QualityIssue.countedFindings(
    (overview.value?.code.stringIssues ?? const <QualityIssue>[]).where(
      (issue) => issue.tone.needsAttention,
    ),
  ),
  none: 0,
);

/// The distinct unknown words written in the app, what the overview's
/// Spelling row counts, those only the tests hold left out; 0 until
/// checked, never starting the check.
final _appSpellingCountProvider = follow(
  spellingProvider,
  (AsyncValue<SpellingReport?> spelling) =>
      spelling.value?.appMisspelled.length ?? 0,
  none: 0,
);

/// The Strings tab's badge: what the overview's Worth a look counts of
/// it, the string issues needing attention and the app's unknown words,
/// so the badge and the overview tell the same number; its sub tabs
/// count everything they list.
final stringsTabCountProvider = Provider<int>(
  (ref) =>
      ref.watch(_stringAttentionCountProvider) +
      ref.watch(_appSpellingCountProvider),
);
