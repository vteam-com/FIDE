part of 'git_repo_controller.dart';

/// What the Git panel shows of a repository: its changes, their line
/// counts, recent commits, and what can be pushed, pulled or amended.
class GitRepoState {
  /// Creates the state of a repository.
  const GitRepoState({
    required this.root,
    required this.status,
    required this.commits,
    required this.stagedStats,
    required this.unstagedStats,
    required this.ahead,
    required this.behind,
    required this.canAmend,
    this.activity,
  });

  /// The network action running, or null.
  final GitActivity? activity;

  /// The repository's top folder, which may sit above the project's, as
  /// in a monorepo: Git lists every path from it, so its actions run
  /// there and its files are found there.
  final String root;

  /// Staged, unstaged and untracked files.
  final GitStatus status;

  /// Recent commits, newest first.
  final List<GitCommit> commits;

  /// Added/removed line counts of staged files, by repository path.
  final Map<String, GitDiffStats> stagedStats;

  /// Added/removed line counts of unstaged and untracked files, by
  /// repository path.
  final Map<String, GitDiffStats> unstagedStats;

  /// Local commits the upstream lacks, waiting to be pushed.
  final int ahead;

  /// Upstream commits not yet pulled.
  final int behind;

  /// Whether the last commit is unpushed, so it can be amended.
  final bool canAmend;

  /// This state with [activity] running.
  GitRepoState withActivity(GitActivity? activity) => GitRepoState(
    root: root,
    status: status,
    commits: commits,
    stagedStats: stagedStats,
    unstagedStats: unstagedStats,
    ahead: ahead,
    behind: behind,
    canAmend: canAmend,
    activity: activity,
  );
}
