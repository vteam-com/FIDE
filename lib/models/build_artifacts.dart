import 'package:fide/constants/app_strings.dart';

/// What a project's build output looks like for one platform, ready to show.
class BuildArtifacts {
  /// Shown while the build directory is still being inspected.
  static const BuildArtifacts pending = BuildArtifacts(
    size: AppStrings.pendingValue,
    lastBuildTime: AppStrings.pendingValue,
  );

  /// Directory holding this platform's output; null when nothing has been
  /// built, or while it is inspected.
  final String? location;

  /// Total size of the output, human readable.
  final String size;

  /// When anything under `build/` last changed.
  final String lastBuildTime;

  /// Creates a description of a platform's build output.
  const BuildArtifacts({
    this.location,
    required this.size,
    required this.lastBuildTime,
  });
}
