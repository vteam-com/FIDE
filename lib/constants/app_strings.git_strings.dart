// ignore: fcheck_hardcoded_strings

part of 'app_strings.dart';

/// Text of the Git tab and the project's Git work: changes, commits, pushes and
/// pulls.
class GitStrings {
  GitStrings._();

  /// The `Enter a commit message first` text.
  static const String commitMessageMissing = 'Enter a commit message first';

  /// The `Commit` button's label.
  static const String commit = 'Commit';

  /// The `Amend` button's label.
  static const String amend = 'Amend';

  /// The commit message field's hint.
  static const String commitMessageHint = 'Enter commit message…';

  /// The commit message field's hint while the AI writes the message.
  static const String commitMessageWritingHint =
      'Writing commit message… Esc to stop';

  /// The tooltip of the button the AI writes the commit message with.
  static const String writeCommitMessage = 'Write Commit Message';

  /// Start of the message shown when the AI commit message fails.
  static const String aiCommitMessageFailed = 'AI commit message: ';

  /// The `Resolve the merge conflicts before committing: stage each file once it is resolved` text.
  static const String resolveConflictsBeforeCommit =
      'Resolve the merge conflicts before committing: stage each file once it is resolved';

  /// The `Write the one-line git commit message of the changes summarized below.` text.
  static const String aiCommitInstruction =
      'Write the one-line git commit message of the changes summarized below.';

  /// The Git tab's changes not staged, and their pane while there are none.
  static const String gitChanges = 'Changes';

  /// The Git tab's files with a merge conflict.
  static const String gitConflicts = 'Conflicts';

  /// The Git tab's staged changes.
  static const String stagedChanges = 'Staged Changes';

  /// The Git tab's untracked files.
  static const String untracked = 'Untracked';

  /// The Git tab's recent commits.
  static const String recentCommits = 'Recent Commits';

  /// The Git tab's changes pane with nothing changed.
  static const String noChanges = 'No changes';

  /// The Git tab's recent commits with none.
  static const String noCommitsYet = 'No commits yet';

  /// Staging a file.
  static const String stage = 'Stage';

  /// Staging every file of a pane.
  static const String stageAll = 'Stage All';

  /// Unstaging a file.
  static const String unstage = 'Unstage';

  /// Unstaging every file of a pane.
  static const String unstageAll = 'Unstage All';

  /// Putting every file of a pane back as committed.
  static const String discardAll = 'Discard All';

  /// The question confirming [AppStrings.discardChanges] of [files].
  static String discardChangesQuestion(List<String> files) =>
      '${files.length == 1 ? 'Discard changes to "${files.first}"?' : 'Discard changes to ${files.length} files?'}'
      '\n\nThis action cannot be undone.';

  /// Fetching the commits the remote has.
  static const String pull = 'Pull';

  /// Sending the commits waiting to the remote.
  static const String push = 'Push';

  /// What a commit's row says of a commit the upstream branch lacks.
  static const String notPushedYet = 'Not pushed yet';

  /// The label of who made a commit.
  static const String author = 'Author';

  /// The label of a state, such as a commit's.
  static const String status = 'Status';

  /// A commit's files when it changed none.
  static const String noFilesChanged = 'No files changed';

  /// What reading a commit's files failed to do.
  static const String readTheFilesChanged = 'read the files changed';

  /// What a commit's row says while its files are read.
  static const String readingTheFilesChanged = 'Reading the files changed…';

  /// The `Git repository initialized successfully` text.
  static const String gitRepositoryInitializedSuccessfully =
      'Git repository initialized successfully';

  /// The `initialize the Git repository` text.
  static const String initializeTheGitRepository =
      'initialize the Git repository';

  /// The `Files staged successfully` text.
  static const String filesStagedSuccessfully = 'Files staged successfully';

  /// The `stage the files` text.
  static const String stageTheFiles = 'stage the files';

  /// The `Files unstaged successfully` text.
  static const String filesUnstagedSuccessfully = 'Files unstaged successfully';

  /// The `unstage the files` text.
  static const String unstageTheFiles = 'unstage the files';

  /// The `Changes discarded successfully` text.
  static const String changesDiscardedSuccessfully =
      'Changes discarded successfully';

  /// The `discard the changes` text.
  static const String discardTheChanges = 'discard the changes';

  /// The `Changes committed successfully` text.
  static const String changesCommittedSuccessfully =
      'Changes committed successfully';

  /// The `commit the changes` text.
  static const String commitTheChanges = 'commit the changes';

  /// The `Last commit amended successfully` text.
  static const String lastCommitAmendedSuccessfully =
      'Last commit amended successfully';

  /// The `amend the last commit` text.
  static const String amendTheLastCommit = 'amend the last commit';

  /// The `Changes pushed successfully` text.
  static const String changesPushedSuccessfully = 'Changes pushed successfully';

  /// The `push the changes` text.
  static const String pushTheChanges = 'push the changes';

  /// The `Changes pulled successfully` text.
  static const String changesPulledSuccessfully = 'Changes pulled successfully';

  /// The `pull the changes` text.
  static const String pullTheChanges = 'pull the changes';

  /// The `get the Git status` text.
  static const String getTheGitStatus = 'get the Git status';

  /// The `get the staged diff` text.
  static const String getTheStagedDiff = 'get the staged diff';
}
