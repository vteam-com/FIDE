import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/health_check.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/sdk_floor.dart';
import 'package:fide/models/source_location.dart';

/// Project health checks: the lock file, the SDK constraints against what
/// the locked packages need, and large files. A failed check
/// is one of the project's quality [issues]; none changes fCheck's quality
/// score. Build errors are `dart analyze`'s and the build's own.
class HealthIndicators {
  /// Whether `pubspec.lock` exists.
  final bool hasPubspecLock;

  /// Project-relative paths of files over the large-file threshold.
  final List<String> largeFiles;

  /// The SDKs the app's packages need more of than its pubspec.yaml
  /// allows.
  final List<SdkGap> sdkGaps;

  /// Creates the indicators of one check.
  const HealthIndicators({
    this.hasPubspecLock = false,
    this.largeFiles = const [],
    this.sdkGaps = const [],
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
    if (largeFiles.length > AppMetric.maxAllowedLargeFiles)
      HealthCheck.largeFiles.issue(
        largeFiles.length,
        rootPath,
        files: largeFiles,
      ),
  ];
}
