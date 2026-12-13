/// What changed under a file or folder of a repository, as git prints it:
/// its last commits, the files changed since the last commit, and their
/// diff against it; each part empty when git can't tell it, as in a
/// repository with no commit yet.
class GitChanges {
  /// Creates the changes git printed: [log], [status] and [diff].
  const GitChanges({
    required this.log,
    required this.status,
    required this.diff,
  });

  /// The last commits touching it, one `hash date subject` per line.
  final String log;

  /// The files changed since the last commit, staged or not, untracked
  /// ones too, as `git status --short` lists them.
  final String status;

  /// Their unified diff against the last commit, moves shown as renames.
  final String diff;
}
