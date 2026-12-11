import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/models/git_file_status.dart';

/// A file a commit changed: its repository [path], how it changed and its
/// line counts.
class GitCommitFile {
  /// Creates the change of [path].
  const GitCommitFile({required this.path, required this.status, this.stats});

  /// The file's path in the repository, after the commit.
  final String path;

  /// How the commit changed it: added, modified, deleted, renamed…
  final GitFileStatus status;

  /// Lines added and removed, and where a moved file came from; null when
  /// git didn't count them.
  final GitDiffStats? stats;
}
