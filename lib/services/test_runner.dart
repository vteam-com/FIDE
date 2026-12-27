import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/generated_files.dart';
import 'package:fide/models/lcov_record.dart';
import 'package:fide/models/output_log.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/test_run_outcome.dart';
import 'package:fide/models/test_suite.dart';
import 'package:fide/services/coverage_harness.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/test_suite_inspector.dart';
import 'package:path/path.dart' as p;

/// A run of some tests with coverage: how it went, whether it was stopped
/// for taking longer than [AppDuration.coverageTestLimit], and what the
/// tests ran of each file.
typedef CoveredTestRun = ({
  TestRunOutcome outcome,
  bool timedOut,
  List<LcovRecord> records,
});

/// Picks the test files of a project's suite to run.
typedef TestSelection = List<String> Function(TestSuite suite);

/// Runs a project's tests, every one or the kind a [TestSelection] picks
/// from its suite, and reports how the suite is organized.
class TestRunner {
  /// Exit code when there are no tests to run or report.
  static const int noTestsExitCode = 1;

  /// Name start of the temporary folder [runCovered] measures into.
  static const String _reportFolder = 'fide_coverage_';

  final FlutterBuildService _builds;
  final TestSuiteInspector _inspector;

  /// Creates a runner running `flutter test` with [_builds] on the tests
  /// [_inspector] finds.
  const TestRunner(this._builds, this._inspector);

  /// Runs `flutter test` on [path], a test file or folder relative to
  /// [projectPath], collecting what it prints rather than streaming it.
  Future<TestRunOutcome> runCollected(String projectPath, String path) async {
    final written = OutputLogChange();
    final exitCode = await _builds.test(
      projectPath,
      BuildOutput(onOutput: written.addOutput, onError: written.addError),
      paths: [path],
    );
    return TestRunOutcome(
      passed: exitCode == 0,
      log: OutputLog.empty.apply(written),
    );
  }

  /// Runs the tests of the file at [path], relative to [projectPath],
  /// whose name holds [name], measuring what they run into a temporary
  /// report: the project's own, which only a full run writes, is left as
  /// it is. Stopped once [cancelled] completes, or after
  /// [limit], as a test can wait forever.
  Future<CoveredTestRun> runCovered(
    String projectPath,
    String path, {
    required String name,
    required Future<void> cancelled,
    Duration limit = AppDuration.coverageTestLimit,
  }) async {
    final folder = await Directory.systemTemp.createTemp(_reportFolder);
    final report = File(p.join(folder.path, GeneratedFiles.lcovName));
    final written = OutputLogChange();
    var timedOut = false;
    Timer? timer;
    try {
      final exitCode = await _builds.test(
        projectPath,
        BuildOutput(
          onOutput: written.addOutput,
          onError: written.addError,
          onProcessStarted: (process) {
            unawaited(cancelled.then((_) => process.kill()));
            timer = Timer(limit, () {
              timedOut = true;
              process.kill();
            });
          },
        ),
        paths: [path],
        coverage: true,
        coveragePath: report.path,
        name: name,
      );
      return (
        outcome: TestRunOutcome(
          passed: exitCode == 0,
          log: OutputLog.empty.apply(written),
        ),
        timedOut: timedOut,
        records: await report.exists()
            ? LcovRecord.parseAll(await report.readAsString())
            : const <LcovRecord>[],
      );
    } finally {
      timer?.cancel();
      await folder.delete(recursive: true);
    }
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
      output.onError(TestStrings.noMatchingTestFilesFound);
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
