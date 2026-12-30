part of 'code_edit_agent.dart';

/// What the agent reads of the project beyond its files, through FIDE:
/// the uses the resolved analysis finds, what `dart analyze` and FIDE's own
/// analyses find, what Git says changed, and how the tests run. Every path
/// is relative to the project root, as the model writes it.
class AgentInsights {
  /// Creates the insights read through the caller's callbacks.
  const AgentInsights({
    required this.findReferences,
    required this.diagnostics,
    required this.findings,
    required this.gitChanges,
    required this.runTests,
  });

  /// Finds the uses of a declaration through the project's resolved
  /// analysis; throws a [StateError] saying why when it can't.
  final UsesFinder findReferences;

  /// What `dart analyze` finds under a file or folder; throws a
  /// [StateError] saying why when it can't analyze.
  final Future<List<DartDiagnostic>> Function(String path) diagnostics;

  /// The problems of a kind FIDE's analyses find in the whole project;
  /// throws a [StateError] saying why when they can't tell.
  final Future<List<QualityIssue>> Function(FindingKind kind) findings;

  /// What changed under a file or folder: its last commits, the files
  /// changed since, and their diff.
  final Future<GitChanges> Function(String path) gitChanges;

  /// Runs the tests of a test file or folder.
  final Future<TestRunOutcome> Function(String path) runTests;
}
