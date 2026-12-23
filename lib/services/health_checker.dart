import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/health_indicators.dart';
import 'package:fide/models/large_file.dart';
import 'package:fide/models/lint_setup.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/sdk_floor.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:path/path.dart' as p;

/// Runs a project's health checks: whether `pubspec.lock` exists, whether
/// pubspec.yaml allows older SDKs than the locked packages need, whether
/// `analysis_options.yaml` turns on lint rules, and which files a clone
/// carries are over the large-file threshold.
class HealthChecker {
  /// Creates the checker listing the project's files with [_walker],
  /// asking [_git] which of them a clone carries, reading its pubspec and
  /// lock with [_config].
  const HealthChecker(
    this._walker,
    this._git, {
    this._config = const ProjectConfigReader(),
  });

  /// Reads the project's pubspec.yaml and pubspec.lock.
  final ProjectConfigReader _config;

  /// Tells which files a clone of the project's repository carries.
  final GitRunner _git;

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
    final options = await _config.readIfExists(paths.analysisOptions);
    return HealthIndicators(
      hasPubspecLock: lock != null,
      largeFiles: await _largeFiles(projectPath),
      sdkGaps: pubspec == null ? const [] : SdkFloor.from(pubspec, lock).gaps,
      hasLintRules: pubspec == null || LintSetup.of(pubspec, options).hasRules,
    );
  }

  /// The files over the large-file threshold, the largest first, then by
  /// path: those a clone of the project's repository carries, as only
  /// they slow clones down, a file `.gitignore` leaves out, such as a
  /// model downloaded at runtime, never counting; every file without a
  /// repository.
  Future<List<LargeFile>> _largeFiles(String projectPath) async {
    final large = <LargeFile>[];
    await for (final file in _filesToSize(projectPath)) {
      final bytes = await _sizeOf(file);
      if (bytes > _largeFileBytes) {
        large.add(
          LargeFile(ProjectPaths(projectPath).relativeOf(file.path), bytes),
        );
      }
    }
    return large..sort(
      (a, b) => switch (b.bytes.compareTo(a.bytes)) {
        0 => a.path.compareTo(b.path),
        final bySize => bySize,
      },
    );
  }

  /// The files whose size counts: those Git lists as carried, sized
  /// alone without walking the folders; every file the walker lists
  /// without a repository.
  Stream<File> _filesToSize(String projectPath) async* {
    final carried = await _git.carriedFiles(projectPath);
    if (carried == null) {
      yield* _walker
          .entities(projectPath)
          .where((entity) => entity is File)
          .cast<File>();
      return;
    }
    for (final path in carried) {
      // Git writes its paths with forward slashes on every system
      yield File(p.joinAll([projectPath, ...p.posix.split(path)]));
    }
  }

  /// How many bytes [file] holds; none when it can't be read, like a
  /// broken symlink.
  static Future<int> _sizeOf(File file) async {
    try {
      return await file.length();
    } on FileSystemException {
      return 0;
    }
  }
}
