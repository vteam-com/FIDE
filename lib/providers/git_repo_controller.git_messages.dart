part of 'git_repo_controller.dart';

/// The user-facing wording of every Git action the Git panel, the native
/// menu and the repository controller run; the service itself only
/// reports what git said.
abstract final class GitMessages {
  /// Outcome of making the project a repository.
  static const GitOutcome initRepository = GitOutcome(
    succeeded: 'Git repository initialized successfully',
    action: 'initialize the Git repository',
  );

  /// Outcome of staging files.
  static const GitOutcome stage = GitOutcome(
    succeeded: 'Files staged successfully',
    action: 'stage the files',
  );

  /// Outcome of unstaging files.
  static const GitOutcome unstage = GitOutcome(
    succeeded: 'Files unstaged successfully',
    action: 'unstage the files',
  );

  /// Outcome of discarding changes.
  static const GitOutcome discard = GitOutcome(
    succeeded: 'Changes discarded successfully',
    action: 'discard the changes',
  );

  /// Outcome of committing.
  static const GitOutcome commit = GitOutcome(
    succeeded: 'Changes committed successfully',
    action: 'commit the changes',
  );

  /// Outcome of amending the last commit.
  static const GitOutcome amend = GitOutcome(
    succeeded: 'Last commit amended successfully',
    action: 'amend the last commit',
  );

  /// Outcome of pushing.
  static const GitOutcome push = GitOutcome(
    succeeded: 'Changes pushed successfully',
    action: 'push the changes',
  );

  /// Outcome of pulling.
  static const GitOutcome pull = GitOutcome(
    succeeded: 'Changes pulled successfully',
    action: 'pull the changes',
  );

  /// What reading the repository's status does, as a failure words it.
  static const String readStatus = 'get the Git status';

  /// What reading the staged diff does, as a failure words it.
  static const String readStagedDiff = 'get the staged diff';

  /// Words [error] from loading the repository: a [GitException] as the
  /// failed status read, anything else as it describes itself.
  static String describeLoadError(Object error) => error is GitException
      ? ReadableError.failed(readStatus, error)
      : ReadableError.describe(error);
}
