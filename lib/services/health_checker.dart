import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/health_indicators.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/sdk_floor.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:path/path.dart' as p;

/// Runs a project's health checks: whether `pubspec.lock` exists, whether
/// pubspec.yaml allows older SDKs than the locked packages need, and which
/// files are over the large-file threshold.
class HealthChecker {
  /// Creates the checker listing the project's files with [_walker],
  /// reading its pubspec and lock with [_config].
  const HealthChecker(
    this._walker, {
    this._config = const ProjectConfigReader(),
  });

  /// Reads the project's pubspec.yaml and pubspec.lock.
  final ProjectConfigReader _config;

  /// Lists the project's files.
  final ProjectFileWalker _walker;

  /// Files over this many bytes are large.
  static const int _largeFileBytes =
      AppMetric.largeFileThresholdMb * AppMetric.bytesPerMegabyte;

  /// Checks the project at [projectPath].
  Future<HealthIndicators> check(String projectPath) async {
    final paths = ProjectPaths(projectPath);
    final lock = await _config.readIfExists(paths.pubspecLock);
    final pubspec = await _config.pubspec(projectPath);
    return HealthIndicators(
      hasPubspecLock: lock != null,
      largeFiles: await _largeFiles(projectPath),
      sdkGaps: pubspec == null ? const [] : SdkFloor.from(pubspec, lock).gaps,
    );
  }

  /// Project-relative paths of the files over the large-file threshold.
  Future<List<String>> _largeFiles(String projectPath) async => [
    await for (final entity in _walker.entities(projectPath))
      if (entity is File && await _isLarge(entity))
        p.relative(entity.path, from: projectPath),
  ];

  /// Whether [file] is over the threshold; false when it can't be read,
  /// like a broken symlink.
  static Future<bool> _isLarge(File file) async {
    try {
      return await file.length() > _largeFileBytes;
    } on FileSystemException {
      return false;
    }
  }
}
