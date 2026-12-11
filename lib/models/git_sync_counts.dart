/// How the current branch and its upstream differ, as of the last fetch:
/// the commits to push and those to pull.
class GitSyncCounts {
  /// Creates the counts of a branch [ahead] of its upstream by commits to
  /// push and [behind] it by commits to pull.
  const GitSyncCounts({required this.ahead, required this.behind});

  /// The counts of a branch in step with its upstream, or without one.
  static const GitSyncCounts none = GitSyncCounts(ahead: 0, behind: 0);

  /// Commits the branch has that its upstream lacks: to push.
  final int ahead;

  /// Commits the upstream has that the branch lacks: to pull.
  final int behind;

  @override
  bool operator ==(Object other) =>
      other is GitSyncCounts && other.ahead == ahead && other.behind == behind;

  @override
  int get hashCode => Object.hash(ahead, behind);

  @override
  String toString() => 'GitSyncCounts(ahead: $ahead, behind: $behind)';
}
