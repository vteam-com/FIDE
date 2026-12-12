part of 'git_runner.dart';

/// A Git command that failed or couldn't be started.
///
/// Carries what git said, not how to tell the user: callers word the
/// failure through `ReadableError.failed`, which reads [toString].
class GitException implements Exception {
  /// The command line that failed, e.g. `git push`.
  final String command;

  /// Git's stderr or the underlying error; empty when there is none.
  final String details;

  /// Creates the failure of [command] with optional [details].
  const GitException(this.command, [this.details = '']);

  /// What git said, else the [command] that failed.
  @override
  String toString() {
    final trimmed = details.trim();
    return trimmed.isEmpty ? command : trimmed;
  }
}
