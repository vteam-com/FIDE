import 'dart:isolate';

import 'package:fide/models/affected_tests.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/import_graph.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/git_status_reader.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/test_runner.dart';
import 'package:path/path.dart' as p;

/// Runs only the tests a project's uncommitted changes can break: the
/// files Git says changed are followed to the test files reaching them
/// through imports, exports and parts.
///
/// A change imports don't tell the effect of (`pubspec.yaml`, an asset, a
/// translation, a package the project depends on by path) runs every
/// test, so none is left out silently. A test reading a file by its path
/// is not followed.
class AffectedTestRunner {
  /// Creates a runner running the tests with [_tests], for the changes
  /// [_status] reads.
  const AffectedTestRunner(this._tests, this._status);

  /// The file whose `testExecutable` wraps every test in its folder and
  /// below, which no test imports.
  static const String _testConfig = 'flutter_test_config.dart';

  final TestRunner _tests;
  final GitStatusReader _status;

  /// Runs the affected tests of the project at [projectPath], streaming
  /// which ones and why, then what they print, to [output]; returns the
  /// exit code, 0 when no test needs to run.
  ///
  /// Throws a `GitException` when the project is in no repository.
  Future<int> run(String projectPath, BuildOutput output) async {
    final affected = await find(projectPath);
    affected.reportLines.forEach(output.onOutput);
    if (affected.isEmpty) return 0;
    return _tests.run(
      projectPath,
      output,
      select: (suite) => affected.runsAll ? suite.testFiles : affected.tests,
    );
  }

  /// The tests the uncommitted changes of the project at [projectPath]
  /// can break.
  ///
  /// Throws a `GitException` when the project is in no repository.
  Future<AffectedTests> find(String projectPath) async {
    final location = await _status.repoLocation(projectPath);
    final repository = location?.topAbove(projectPath) ?? projectPath;
    final status = await _status.status(repository);
    final changed = [
      for (final path in status.changedPaths) p.join(repository, path),
    ];
    // Every Dart file of the project is read and parsed
    return Isolate.run(() => _trace(projectPath, changed));
  }

  /// The tests of the project at [projectPath] reaching the files at the
  /// absolute paths [changed].
  static AffectedTests _trace(String projectPath, List<String> changed) {
    final paths = ProjectPaths(projectPath);
    final project = p.normalize(projectPath);
    final roots = {
      project,
      ...?ProjectConfigReader.packageConfigIn(projectPath)?.roots.values,
    };
    final own = <String>[];
    for (final path in changed) {
      // The innermost package holding the file, as an example's folder is
      // in the package it depends on
      final holders = roots.where((root) => p.isWithin(root, path));
      if (holders.isEmpty) continue;
      final package = holders.reduce((a, b) => a.length > b.length ? a : b);
      final shown = paths.relativeOf(path);
      if (package == project) {
        own.add(shown);
      } else if (!_changesNoTest(ProjectPaths(package).relativeOf(path))) {
        // A package the project depends on: its libraries reach any test
        return AffectedTests(changed: [shown], untraced: shown);
      }
    }
    own.sort();
    final traced = [
      for (final path in own)
        if (!_changesNoTest(path)) path,
    ];
    for (final path in traced) {
      if (!isDartPath(path)) {
        return AffectedTests(changed: own, untraced: path);
      }
    }
    if (traced.isEmpty) return AffectedTests(changed: own);
    return AffectedTests(changed: own, tests: _testsReaching(paths, traced));
  }

  /// The test files of the project at [paths] reaching a file of
  /// [changed], sorted.
  static List<String> _testsReaching(ProjectPaths paths, List<String> changed) {
    final graph = ImportGraph.parse({
      for (final file in const ProjectFileWalker().dartFilesSync(paths.root))
        paths.relativeOf(file): ?ProjectConfigReader.readOrNullSync(file),
    }, packageName: ProjectConfigReader.packageNameIn(paths.root));
    final reaching = graph.reaching(changed);
    final wrapped = [
      for (final path in reaching)
        if (p.posix.basename(path) == _testConfig) p.posix.dirname(path),
    ];
    return [
      for (final path in graph.edges.keys)
        if (_isTest(path) &&
            (reaching.contains(path) ||
                wrapped.any((folder) => p.posix.isWithin(folder, path))))
          path,
    ]..sort();
  }

  /// Whether the file at [path] is a test that runs without a device.
  static bool _isTest(String path) =>
      path.startsWith('${ProjectPaths.testFolder}/') &&
      path.endsWith(ProjectPaths.testSuffix);

  /// Whether no test under `test/` can depend on the file at [path]:
  /// documentation, the analyzer's options and the platforms' native
  /// projects.
  static bool _changesNoTest(String path) =>
      const {
        FileExtension.md,
        FileExtension.markdown,
      }.contains(fileExtensionOf(path)) ||
      path == ProjectPaths.analysisOptionsFile ||
      FlutterPlatform.values.any(
        (platform) => path.startsWith('${platform.name}/'),
      );
}
