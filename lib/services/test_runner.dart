import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/output_log.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/test_suite.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/services/coverage_harness.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/test_suite_inspector.dart';
import 'package:path/path.dart' as p;

/// Picks the test files of a project's suite to run.
typedef TestSelection = List<String> Function(TestSuite suite);

/// Runs a project's tests, every one or the kind a [TestSelection] picks
/// from its suite, and reports how the suite is organized.
class TestRunner {
  /// Exit code when there are no tests to run or report.
  static const int noTestsExitCode = 1;

  final FlutterBuildService _builds;
  final TestSuiteInspector _inspector;

  /// Creates a runner running `flutter test` with [_builds] on the tests
  /// [_inspector] finds.
  const TestRunner(this._builds, this._inspector);

  /// Runs `flutter test` on [path], a test file or folder relative to
  /// [projectPath], for the AI agent: the line it ends on when every test
  /// passes, else the failures (each failed test's report and stack
  /// trace, as the console's Errors filter shows them), cut to
  /// [AppMetric.aiBuildErrorChars].
  Future<String> failuresOf(String projectPath, String path) async {
    final written = OutputLogChange();
    final exitCode = await _builds.test(
      projectPath,
      BuildOutput(onOutput: written.addOutput, onError: written.addError),
      paths: [path],
    );
    final log = OutputLog.empty.apply(written);
    if (exitCode == 0) {
      final last = const LineSplitter()
          .convert(log.output)
          .lastWhere((line) => line.trim().isNotEmpty, orElse: () => '');
      return 'Tests passed. ${last.trim()}';
    }
    final failures = log.errorEntries.isEmpty ? log.text : log.errorEntries;
    return 'Tests failed:\n${failures.truncated(AppMetric.aiBuildErrorChars)}';
  }

  /// Runs `flutter test` in [projectPath] on the files [select] picks from
  /// the suite, streaming to [output]; returns the exit code,
  /// [noTestsExitCode] when [select] picks none.
  ///
  /// With no [select], runs every test with coverage, adding the
  /// [CoverageHarness] test so the report counts the libraries no test
  /// imports: only a full run writes the report, as a part of the tests
  /// would report too little.
  Future<int> run(
    String projectPath,
    BuildOutput output, {
    TestSelection? select,
  }) async {
    if (select == null) {
      final harness = await Isolate.run(
        () => const CoverageHarness().write(projectPath),
      );
      final hasTests = Directory(p.join(projectPath, ProjectPaths.testFolder))
          .existsSync();
      return _builds.test(
        projectPath,
        output,
        paths: [if (hasTests) ProjectPaths.testFolder, ?harness],
        coverage: true,
      );
    }
    final suite = await _inspector.inspect(projectPath) ?? const TestSuite();
    final paths = select(suite);
    if (paths.isEmpty) {
      output.onError('No matching test files found under test/');
      return noTestsExitCode;
    }
    return _builds.test(projectPath, output, paths: paths);
  }

  /// Writes the structure of the suite in [projectPath] to [output];
  /// returns [noTestsExitCode] when the project has no tests folder.
  Future<int> reportStructure(String projectPath, BuildOutput output) async {
    final suite = await _inspector.inspect(projectPath);
    if (suite == null) return noTestsExitCode;
    suite.reportLines.forEach(output.onOutput);
    return 0;
  }
}
