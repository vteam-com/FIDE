part of 'git_repo_controller.dart';

/// How a Git action's outcome is worded for the user: what to show when
/// it [succeeded], and the [action] a failure says it failed to do.
class GitOutcome {
  /// What to show when the action succeeded.
  final String succeeded;

  /// What the action does, as a failure words it: `push the changes`
  /// reads `Failed to push the changes: …`.
  final String action;

  /// Creates the wording of an action that does [action].
  const GitOutcome({required this.succeeded, required this.action});

  /// What the user reads when the action failed with [error].
  String failure(Object error) => ReadableError.failed(action, error);
}
