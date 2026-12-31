import 'package:fide/models/status_tone.dart';

/// How the tests of one file went.
class TestFileResult {
  /// Creates the result of the test file at [path].
  const TestFileResult({
    required this.path,
    this.passed = 0,
    this.failed = 0,
    this.skipped = 0,
    this.isDone = false,
    this.took = Duration.zero,
  });

  /// How many of its tests failed; one when it did not load.
  final int failed;

  /// Whether every test of the file ended.
  final bool isDone;

  /// How many of its tests passed.
  final int passed;

  /// The test file's absolute path.
  final String path;

  /// How many of its tests were skipped.
  final int skipped;

  /// How long its tests ran so far, loading it aside.
  final Duration took;

  /// Its tests that ended.
  int get tests => passed + failed + skipped;

  /// How it goes: an error once a test failed, a success once every test
  /// ended without, neutral until then.
  StatusTone get tone => failed > 0
      ? StatusTone.error
      : isDone
      ? StatusTone.success
      : StatusTone.neutral;
}
