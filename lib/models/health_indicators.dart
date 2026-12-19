import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/byte_size.dart';
import 'package:fide/models/health_check.dart';
import 'package:fide/models/large_file.dart';
import 'package:fide/models/lint_setup.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/sdk_floor.dart';
import 'package:fide/models/source_location.dart';
import 'package:path/path.dart' as p;

/// Project health checks: the lock file, the SDK constraints against what
/// the locked packages need, whether lint rules are on, and large files. A failed check
/// is one of the project's quality [issues]; none changes fCheck's quality
/// score. Build errors are `dart analyze`'s and the build's own.
class HealthIndicators {
  /// Whether `pubspec.lock` exists.
  final bool hasPubspecLock;

  /// The files a clone carries over the large-file threshold, the
  /// largest first.
  final List<LargeFile> largeFiles;

  /// The SDKs the app's packages need more of than its pubspec.yaml
  /// allows.
  final List<SdkGap> sdkGaps;

  /// Whether `analysis_options.yaml` turns on lint rules ([LintSetup]);
  /// true when that can't be told, without a pubspec.yaml.
  final bool hasLintRules;

  /// Creates the indicators of one check.
  const HealthIndicators({
    this.hasPubspecLock = false,
    this.largeFiles = const [],
    this.sdkGaps = const [],
    this.hasLintRules = true,
  });

  /// The failed checks as the issues the project's quality lists, the
  /// files they name located under [rootPath] (the project folder) when
  /// known.
  List<QualityIssue> issues(String? rootPath) => [
    if (!hasPubspecLock) HealthCheck.missingLock.issue(1, rootPath),
    if (sdkGaps.isNotEmpty)
      HealthCheck.sdkBelowPackages.issue(
        sdkGaps.length,
        rootPath,
        quickFixes: const [QuickFix.raiseSdkConstraint],
        findings: [
          if (rootPath != null)
            for (final gap in sdkGaps)
              QualityFinding(
                location: SourceLocation(
                  ProjectPaths(rootPath).pubspec,
                  gap.line,
                ),
                text:
                    '${gap.name}: pubspec.yaml allows '
                    '${gap.declared ?? 'any version'}, the packages need '
                    '${gap.needed} or later',
              ),
        ],
      ),
    if (!hasLintRules)
      HealthCheck.noLintRules.issue(
        1,
        rootPath,
        quickFixes: const [QuickFix.addLintRules],
      ),
    if (largeFiles.length > AppMetric.maxAllowedLargeFiles)
      HealthCheck.largeFiles.issue(
        largeFiles.length,
        rootPath,
        findings: [
          if (rootPath != null)
            for (final file in largeFiles)
              QualityFinding(
                location: SourceLocation(p.join(rootPath, file.path), 1),
                text: [
                  file.path,
                  file.bytes.readableSize,
                ].join(AppStrings.factSeparator),
              ),
        ],
      ),
  ];
}
