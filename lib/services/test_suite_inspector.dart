import 'dart:io';
import 'dart:isolate';

import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/test_suite.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:path/path.dart' as p;

/// Finds a Flutter project's tests and sorts them into unit and widget
/// tests, for the Test panel.
class TestSuiteInspector {
  /// Creates an inspector listing the test files with [_walker].
  const TestSuiteInspector(this._walker);

  final ProjectFileWalker _walker;

  /// The tests of the project at [projectPath], each list sorted by path;
  /// null when it has no [ProjectPaths.testFolder].
  Future<TestSuite?> inspect(String projectPath) async {
    final testDir = Directory(p.join(projectPath, ProjectPaths.testFolder));
    if (!await testDir.exists()) return null;

    final paths = ProjectPaths(projectPath);
    final tests = <String>[];
    final otherFiles = <String>[];
    await for (final file in _walker.walk(testDir.path)) {
      final path = paths.relativeOf(file.path);
      (path.endsWith(ProjectPaths.testSuffix) ? tests : otherFiles).add(path);
    }
    // Reading and parsing every test file stays off the UI isolate
    final widgetTests = await Isolate.run(
      () => {
        for (final path in tests)
          if (_isWidgetTest(paths.absoluteOf(path))) path,
      },
    );
    final unitTests = [
      for (final path in tests)
        if (!widgetTests.contains(path)) path,
    ];
    return TestSuite(
      unitTests: unitTests..sort(),
      widgetTests: widgetTests.toList()..sort(),
      otherFiles: otherFiles..sort(),
      hasIntegrationTests: await Directory(
        p.join(projectPath, ProjectPaths.integrationTestFolder),
      ).exists(),
    );
  }

  /// Whether the test file at [path] calls `testWidgets`, which makes it a
  /// widget test; false when it can't be read.
  static bool _isWidgetTest(String path) =>
      switch (ProjectConfigReader.readOrNullSync(path)) {
        final content? => callsFunction(
          parseDart(content).unit,
          CodeTaxonomy.testWidgetsFunction,
        ),
        null => false,
      };
}
