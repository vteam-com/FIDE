import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/test_failure.dart';
import 'package:fide/models/test_file_result.dart';

/// How a run of `flutter test` is going, or how it went: told test by test
/// as they end, so a failure can be opened and fixed while the others
/// still run.
class TestResults {
  /// Creates the results of a run.
  const TestResults({
    this.files = const [],
    this.failures = const [],
    this.fileCount = 0,
    this.running,
    this.isRunning = true,
  });

  /// The tests that failed and the test files that did not load, in the
  /// order they did.
  final List<TestFailure> failures;

  /// How many test files the run holds; 0 until it is known.
  final int fileCount;

  /// The test files that started, in that order.
  final List<TestFileResult> files;

  /// Whether the run still goes on.
  final bool isRunning;

  /// The test running, after its file's name; null between tests.
  final String? running;

  /// The test files whose every test ended.
  int get filesDone => files.where((file) => file.isDone).length;

  /// The tests that failed, each file not loading counted as one.
  int get failed => failures.length;

  /// The test files holding a failure, absolute paths, each once.
  Set<String> get failedFiles => {
    for (final failure in failures) failure.location.path,
  };

  /// The tests that passed.
  int get passed => files.fold(0, (sum, file) => sum + file.passed);

  /// The share of the test files done, from 0 to 1.
  double get progress =>
      fileCount == 0 ? 0 : (filesDone / fileCount).clamp(0, 1).toDouble();

  /// The tests skipped.
  int get skipped => files.fold(0, (sum, file) => sum + file.skipped);

  /// The results in a line: `120 tests passed · 2 failed · 1 skipped`.
  String get summary => [
    TestStrings.testsPassed(passed.count(AppStrings.testNoun)),
    if (failed > 0) TestStrings.testsFailed(failed.localized),
    if (skipped > 0) TestStrings.testsSkipped(skipped.localized),
  ].join(AppStrings.factSeparator);

  /// These results once the run ended, or was stopped.
  TestResults get ended => TestResults(
    files: files,
    failures: failures,
    fileCount: fileCount,
    isRunning: false,
  );
}
