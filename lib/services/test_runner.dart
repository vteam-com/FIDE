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
import 'package:fide/services/coverage_updater.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/test_event_reader.dart';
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

  /// Name start of the temporary folder a run of some tests measures into.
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

  /// Runs the test files at [paths], relative to [projectPath], only the
  /// tests whose name holds [name] when given, measuring what they run
  /// into a temporary report: the project's own is left as it is. Stopped
  /// once [cancelled] completes, or after [limit], when there is one, as a
  /// test can wait forever.
  Future<CoveredTestRun> runCovered(
    String projectPath,
    List<String> paths, {
    String? name,
    required Future<void> cancelled,
    Duration? limit = AppDuration.coverageTestLimit,
  }) async {
    final written = OutputLogChange();
    var timedOut = false;
    Timer? timer;
    try {
      final (exitCode, records) = await _measured(
        (reportPath) => _builds.test(
          projectPath,
          BuildOutput(
            onOutput: written.addOutput,
            onError: written.addError,
            onProcessStarted: (process) {
              unawaited(cancelled.then((_) => process.kill()));
              if (limit == null) return;
              timer = Timer(limit, () {
                timedOut = true;
                process.kill();
              });
            },
          ),
          paths: paths,
          coverage: true,
          coveragePath: reportPath,
          name: name,
        ),
      );
      return (
        outcome: TestRunOutcome(
          passed: exitCode == 0,
          log: OutputLog.empty.apply(written),
        ),
        timedOut: timedOut,
        records: records,
      );
    } finally {
      timer?.cancel();
    }
  }

  /// Runs the test files [tests] of [projectPath], every one reaching a
  /// file of [changed], absolute paths, streaming to [output]; returns the
  /// exit code, 0 with nothing to run.
  ///
  /// Once the project has a coverage report, what they run of [changed]
  /// replaces what it holds ([CoverageUpdater.replace]), the
  /// [CoverageHarness] loading the changed files no test imports; a run
  /// stopped before its end measures nothing. [onEvent] is told each
  /// event of the run.
  Future<int> runChanged(
    String projectPath,
    BuildOutput output, {
    required List<String> tests,
    required List<String> changed,
    TestEventListener? onEvent,
  }) async {
    final hasReport = File(ProjectPaths(projectPath).coverageLcov).existsSync();
    final harness = hasReport
        ? await Isolate.run(
            () => const CoverageHarness().writeChanged(projectPath, changed),
          )
        : null;
    final paths = [...tests, ?harness?.path];
    if (paths.isEmpty) return 0;
    if (!hasReport) {
      return _streamed(projectPath, output, onEvent, paths: paths);
    }
    final startedAt = DateTime.now();
    final (exitCode, records) = await _measured(
      (reportPath) => _streamed(
        projectPath,
        output,
        onEvent,
        paths: paths,
        coverage: true,
        coveragePath: reportPath,
      ),
    );
    if (records.isNotEmpty) {
      final files = harness?.files ?? const <String>{};
      await Isolate.run(
        () => CoverageUpdater.replace(
          projectPath,
          records,
          files: files,
          at: startedAt,
        ),
      );
    }
    return exitCode;
  }

  /// Runs the test files at [paths] of [projectPath], measuring their
  /// [coverage] into [coveragePath] when asked, telling [onEvent] each
  /// event of the run ([TestEventReader]) and [output] what a person
  /// reads of them; returns the exit code.
  Future<int> _streamed(
    String projectPath,
    BuildOutput output,
    TestEventListener? onEvent, {
    required List<String> paths,
    bool coverage = false,
    String? coveragePath,
  }) {
    final events = TestEventReader(projectPath, output);
    return _builds.test(
      projectPath,
      BuildOutput(
        onOutput: (line) {
          events.add(line);
          onEvent?.call(events);
        },
        onError: output.onError,
        onProcessStarted: output.onProcessStarted,
      ),
      paths: paths,
      coverage: coverage,
      coveragePath: coveragePath,
      asEvents: true,
    );
  }

  /// Runs [test], given the path of a temporary report to measure into;
  /// returns its exit code and the records of that report, none when the
  /// run ended before writing it.
  static Future<(int, List<LcovRecord>)> _measured(
    Future<int> Function(String reportPath) test,
  ) async {
    final folder = await Directory.systemTemp.createTemp(_reportFolder);
    final report = File(p.join(folder.path, GeneratedFiles.lcovName));
    try {
      final exitCode = await test(report.path);
      return (
        exitCode,
        await report.exists()
            ? LcovRecord.parseAll(await report.readAsString())
            : const <LcovRecord>[],
      );
    } finally {
      await folder.delete(recursive: true);
    }
  }

  /// Runs `flutter test` in [projectPath] on the files [select] picks from
  /// the suite, streaming to [output], telling [onEvent] each event of the
  /// run; returns the exit code, [noTestsExitCode] when [select] picks
  /// none.
  ///
  /// With no [select], runs every test with coverage, adding the
  /// [CoverageHarness] test so the report counts the libraries no test
  /// imports: only a full run writes the whole report, as a part of the
  /// tests would report too little.
  Future<int> run(
    String projectPath,
    BuildOutput output, {
    TestSelection? select,
    TestEventListener? onEvent,
  }) async {
    if (select == null) {
      final harness = await Isolate.run(
        () => const CoverageHarness().write(projectPath),
      );
      final hasTests = Directory(p.join(projectPath, ProjectPaths.testFolder))
          .existsSync();
      return _streamed(
        projectPath,
        output,
        onEvent,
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
    return _streamed(projectPath, output, onEvent, paths: paths);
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
