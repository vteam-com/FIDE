import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/status_tone.dart';

/// One project health check, with how serious a failure is and the best
/// practice that fixes it; a failure is listed among the project's quality
/// issues.
enum HealthCheck {
  /// `pubspec.lock` is missing.
  missingLock(
    tone: StatusTone.warning,
    guidance: PackageStrings.lockFileGuidance,
  ),

  /// An app's pubspec.yaml allows older Dart or Flutter SDKs than its
  /// locked packages need, as pubspec.lock tells.
  sdkBelowPackages(
    tone: StatusTone.warning,
    guidance: PackageStrings.pubspecLockRecordsTheOldest,
  ),

  /// `analysis_options.yaml` turns on no lint rules, so `dart analyze`
  /// reports only errors and warnings.
  noLintRules(
    tone: StatusTone.warning,
    guidance: PackageStrings.withoutLintRulesDartAnalyze,
  ),

  /// Files are over the large-file threshold.
  largeFiles(
    tone: StatusTone.info,
    guidance: PackageStrings.largeFilesGuidance,
  );

  const HealthCheck({required this.tone, required this.guidance});

  /// The best practice that fixes a failed check, as Markdown.
  final String guidance;

  /// How serious a failed check is.
  final StatusTone tone;

  /// What is wrong when the check found [count] occurrences.
  String issueLabel(int count) => switch (this) {
    missingLock => PackageStrings.missingPubspecLock,
    sdkBelowPackages => PackageStrings.sdkConstraintBelowWhatThe,
    noLintRules => PackageStrings.noLintRules,
    largeFiles => PackageStrings.countLargeFiles(count),
  };

  /// The issue of the check failing [count] times, with how to fix it
  /// and [findings]; offering [quickFixes], and the AI only without one.
  QualityIssue issue(
    int count,
    String? rootPath, {
    List<QualityFinding> findings = const [],
    List<QuickFix> quickFixes = const [],
  }) => QualityIssue(
    tone: tone,
    label: issueLabel(count),
    guidance: guidance,
    rootPath: rootPath,
    quickFixes: quickFixes,
    aiVerb: quickFixes.isEmpty ? AppStrings.fix : null,
    findings: findings,
  );
}
