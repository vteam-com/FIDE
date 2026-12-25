import 'package:fide/constants/constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/git_commit.dart';
import 'package:fide/models/git_commit_file.dart';
import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/models/git_remote.dart';
import 'package:fide/models/git_sync_counts.dart';
import 'package:fide/services/git_porcelain.dart';
import 'package:fide/services/git_runner.dart';

/// Reads a repository's history: its recent commits and what each
/// changed, its remote, and how the current branch and its upstream
/// differ.
class GitHistory {
  /// Creates a history reader running git through [_git].
  const GitHistory(this._git);

  final GitRunner _git;

  /// Whether the last commit can be amended safely: HEAD exists and no
  /// remote-tracking branch contains it yet (it has not been pushed).
  Future<bool> canAmend(String path) async {
    final remoteBranches = await _git.outputOf(path, [
      DataKeys.branch,
      '--remotes',
      '--contains',
      DataKeys.head,
    ]);
    return remoteBranches != null && remoteBranches.trim().isEmpty;
  }

  /// The files the commit [hash] changed, in the order git lists them,
  /// a merge's against its first parent; empty when git fails.
  Future<List<GitCommitFile>> commitFiles(String path, String hash) async {
    const base = [
      DataKeys.show,
      '--format=',
      '--diff-merges=first-parent',
      '-M',
      '-z',
    ];
    final (names, counts) = await (
      _git.outputOf(path, [...base, '--name-status', hash]),
      _git.outputOf(path, [...base, '--numstat', hash]),
    ).wait;
    final stats = GitDiffStats.parseNumstat(
      counts ?? '',
      recordSeparator: GitRunner.nul,
    );
    return [
      for (final MapEntry(key: file, value: status)
          in GitPorcelain.parseNameStatus(names ?? '').entries)
        GitCommitFile(path: file, status: status, stats: stats[file]),
    ];
  }

  /// Updates the remote-tracking branches so [syncCounts] sees new remote
  /// commits; true when the fetch succeeds.
  Future<bool> fetch(String path) => _git.succeeds(path, ['fetch', '--quiet']);

  /// Up to [count] recent commits, newest first, each with its author,
  /// date and whether it still waits to be pushed; empty when git fails.
  Future<List<GitCommit>> recentCommits(
    String path, {
    int count = AppMetric.gitCommitDefaultCount,
  }) async {
    final output = await _git.outputOf(path, [
      DataKeys.log,
      '--format=%H%x09%ct%x09%an%x09%s',
      '-n',
      count.toString(),
    ]);
    if (output == null) return [];
    final unpushed = await _unpushedHashes(path);
    return [
      for (final line in output.split('\n'))
        if (line.isNotEmpty) ?GitPorcelain.parseCommit(line, unpushed),
    ];
  }

  /// The web site of the remote the current branch pulls from (else
  /// `origin`); null when there is none, or it is no network address.
  Future<GitRemote?> remote(String path) async {
    final url = await _git.outputOf(path, ['ls-remote', '--get-url']);
    return url == null ? null : GitRemote.parse(url);
  }

  /// Commits the current branch has that its upstream lacks (to push) and
  /// the reverse (to pull), as of the last [fetch]; both zero when the
  /// branch has no upstream.
  Future<GitSyncCounts> syncCounts(String path) async {
    final output = await _git.outputOf(path, [
      'rev-list',
      '--left-right',
      '--count',
      'HEAD...@{upstream}',
    ]);
    return GitPorcelain.parseSyncCounts(output);
  }

  /// Full hashes of the commits the upstream branch lacks; empty when the
  /// branch has no upstream.
  Future<Set<String>> _unpushedHashes(String path) async {
    final output = await _git.outputOf(path, ['rev-list', '@{upstream}..HEAD']);
    return (output ?? '').split('\n').where((h) => h.isNotEmpty).toSet();
  }
}
