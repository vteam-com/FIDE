import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
import 'package:path/path.dart' as p;

/// One project health check, with how serious a failure is and the best
/// practice that fixes it; a failure is listed among the project's quality
/// issues.
enum HealthCheck {
  /// `pubspec.lock` is missing.
  missingLock(
    tone: StatusTone.warning,
    guidance: AppStrings.runFlutterPubGetTo,
  ),

  /// An app's pubspec.yaml allows older Dart or Flutter SDKs than its
  /// locked packages need, as pubspec.lock tells.
  sdkBelowPackages(
    tone: StatusTone.warning,
    guidance:
        'pubspec.lock records the oldest Dart and Flutter SDKs every '
        'package the app locks accepts, transitive ones included: the '
        'oldest the app builds with. A lower bound in pubspec.yaml under '
        'that claims support the app does not have, and runs its own code '
        'at an older language version than it could. Raise the bound of '
        '`environment:` to what the packages need; `dart analyze` may then '
        'report lints of the newer language version.',
  ),

  /// Files are over the large-file threshold.
  largeFiles(
    tone: StatusTone.info,
    guidance:
        'Files over ${AppMetric.largeFileThresholdMb} MB slow down '
        'clones and builds: compress images and media, download '
        'large data at runtime, or track them with Git LFS.',
  );

  const HealthCheck({required this.tone, required this.guidance});

  /// The best practice that fixes a failed check, as Markdown.
  final String guidance;

  /// How serious a failed check is.
  final StatusTone tone;

  /// What is wrong when the check found [count] occurrences.
  String issueLabel(int count) => switch (this) {
    missingLock => 'Missing pubspec.lock',
    sdkBelowPackages => 'SDK constraint below what the packages need',
    largeFiles => '$count large files',
  };

  /// The issue of the check failing [count] times, with how to fix it
  /// and, when [rootPath] (the project folder) is known, where each of
  /// the project-relative [files] it found is, then [findings]; offering
  /// [quickFixes], and the AI only without one.
  QualityIssue issue(
    int count,
    String? rootPath, {
    List<String> files = const [],
    List<QualityFinding> findings = const [],
    List<QuickFix> quickFixes = const [],
  }) => QualityIssue(
    tone: tone,
    label: issueLabel(count),
    guidance: guidance,
    rootPath: rootPath,
    quickFixes: quickFixes,
    aiVerb: quickFixes.isEmpty ? AppStrings.fix : null,
    findings: [
      if (rootPath != null)
        for (final file in files)
          QualityFinding(
            location: SourceLocation(p.join(rootPath, file), 1),
            text: p.basename(file),
          ),
      ...findings,
    ],
  );
}
