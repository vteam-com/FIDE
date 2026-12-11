import 'package:fide/models/git_diff_stats.dart';

/// Added/removed line counts of every changed file of a repository, keyed
/// by repository-relative path, as the Git panel lists them.
class GitChangeStats {
  /// Creates the counts of the [staged] and [unstaged] changes.
  const GitChangeStats({required this.staged, required this.unstaged});

  /// The counts of a repository without changes.
  static const GitChangeStats none = GitChangeStats(staged: {}, unstaged: {});

  /// The index compared to HEAD.
  final Map<String, GitDiffStats> staged;

  /// The working copy compared to the index, untracked files counted as
  /// wholly added.
  final Map<String, GitDiffStats> unstaged;
}
