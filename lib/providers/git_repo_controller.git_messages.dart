part of 'git_repo_controller.dart';

/// The user-facing wording of every Git action the Git panel, the native
/// menu and the repository controller run; the service itself only
/// reports what git said.
abstract final class GitMessages {
  /// Outcome of making the project a repository.
  static const GitOutcome initRepository = GitOutcome(
    succeeded: GitStrings.gitRepositoryInitializedSuccessfully,
    action: GitStrings.initializeTheGitRepository,
  );

  /// Outcome of staging files.
  static const GitOutcome stage = GitOutcome(
    succeeded: GitStrings.filesStagedSuccessfully,
    action: GitStrings.stageTheFiles,
  );

  /// Outcome of unstaging files.
  static const GitOutcome unstage = GitOutcome(
    succeeded: GitStrings.filesUnstagedSuccessfully,
    action: GitStrings.unstageTheFiles,
  );

  /// Outcome of staging one change of a file.
  static const GitOutcome stageChange = GitOutcome(
    succeeded: GitStrings.changeStaged,
    action: GitStrings.stageTheChange,
  );

  /// Outcome of unstaging one change of a file.
  static const GitOutcome unstageChange = GitOutcome(
    succeeded: GitStrings.changeUnstaged,
    action: GitStrings.unstageTheChange,
  );

  /// Outcome of discarding changes.
  static const GitOutcome discard = GitOutcome(
    succeeded: GitStrings.changesDiscardedSuccessfully,
    action: GitStrings.discardTheChanges,
  );

  /// Outcome of committing.
  static const GitOutcome commit = GitOutcome(
    succeeded: GitStrings.changesCommittedSuccessfully,
    action: GitStrings.commitTheChanges,
  );

  /// Outcome of amending the last commit.
  static const GitOutcome amend = GitOutcome(
    succeeded: GitStrings.lastCommitAmendedSuccessfully,
    action: GitStrings.amendTheLastCommit,
  );

  /// Outcome of pushing.
  static const GitOutcome push = GitOutcome(
    succeeded: GitStrings.changesPushedSuccessfully,
    action: GitStrings.pushTheChanges,
  );

  /// Outcome of pulling.
  static const GitOutcome pull = GitOutcome(
    succeeded: GitStrings.changesPulledSuccessfully,
    action: GitStrings.pullTheChanges,
  );

  /// What reading the repository's status does, as a failure words it.
  static const String readStatus = GitStrings.getTheGitStatus;

  /// What reading the staged diff does, as a failure words it.
  static const String readStagedDiff = GitStrings.getTheStagedDiff;

  /// Words [error] from loading the repository: a [GitException] as the
  /// failed status read, anything else as it describes itself.
  static String describeLoadError(Object error) => error is GitException
      ? ReadableError.failed(readStatus, error)
      : ReadableError.describe(error);
}
