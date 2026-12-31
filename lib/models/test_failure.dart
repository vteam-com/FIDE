import 'package:fide/models/source_location.dart';

/// A test that failed, or a test file that did not load.
class TestFailure {
  /// Creates the failure of the test [name], declared at [location], for
  /// [reason]; [details] tells it in full.
  const TestFailure({
    required this.name,
    required this.location,
    required this.reason,
    required this.details,
  });

  /// The reason with where it was thrown, for the log and the AI.
  final String details;

  /// The test file's absolute path and the line the test is declared on.
  final SourceLocation location;

  /// The test's name, its groups' first.
  final String name;

  /// Why it failed: what was expected and what was found, or the
  /// exception thrown.
  final String reason;
}
