import 'package:fide/models/output_log.dart';

/// How a run of `flutter test` went: whether every test passed, and what
/// it printed.
class TestRunOutcome {
  /// Creates the outcome of a run that [passed] or not, having printed
  /// [log].
  const TestRunOutcome({required this.passed, required this.log});

  /// Whether every test it ran passed.
  final bool passed;

  /// What it printed, in the order it came.
  final OutputLog log;
}
