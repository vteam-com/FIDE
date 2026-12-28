import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/models/git_file_status.dart';

/// The files of a [GitStatus]'s lists, as sets to look a path up in.
typedef _Lookups = ({
  Set<String> conflicted,
  Set<String> staged,
  Set<String> unstaged,
  Set<String> untracked,
});

/// The changes of a repository's work tree as `git status` lists them:
/// staged, unstaged, untracked and conflicted files, by repository path.
class GitStatus {
  /// Files with changes in the index.
  final List<String> staged;

  /// Tracked files with changes in the work tree not yet staged.
  final List<String> unstaged;

  /// Files git doesn't track, each listed one by one.
  final List<String> untracked;

  /// Creates the status of the [staged], [unstaged] and [untracked] files.
  GitStatus({
    required this.staged,
    required this.unstaged,
    required this.untracked,
  });

  /// Hash lookups for [statusOf], built on first use so tagging every
  /// node of a large tree stays linear instead of scanning the lists per
  /// file; dropped by [addMove], which changes the lists, so they are
  /// built again from what the lists hold then.
  _Lookups? _lookups;

  /// [_lookups], built from the lists when missing.
  _Lookups get _sets => _lookups ??= (
    conflicted: conflicted.toSet(),
    staged: staged.toSet(),
    unstaged: unstaged.toSet(),
    untracked: untracked.toSet(),
  );

  /// Files with a merge conflict to resolve, each listed here only, not
  /// among the staged or unstaged ones; staging one marks it resolved.
  final List<String> conflicted = [];

  /// What each staged file's change is (added, modified, renamed, copied
  /// or deleted).
  final Map<String, GitFileStatus> stagedKinds = {};

  /// What each unstaged file's change is (modified, renamed or deleted).
  final Map<String, GitFileStatus> unstagedKinds = {};

  /// Where each staged rename or copy came from in HEAD, by its new path.
  final Map<String, String> stagedMovedFrom = {};

  /// Where each unstaged rename moved from in the index, by its new path:
  /// a file deleted from the work tree that git pairs with an untracked
  /// one alike ([addMove]).
  final Map<String, String> unstagedMovedFrom = {};

  /// The line counts of the unstaged moves git paired while the status
  /// was read, by new path, kept so counting the changes' lines doesn't
  /// pair them again, which copies the index and diffs the work tree.
  final Map<String, GitDiffStats> unstagedMoveStats = {};

  /// Files the move of [from], deleted from the work tree, to the
  /// untracked [to] as one unstaged rename at [to], in place of the
  /// deletion; nothing unless [from] is an unstaged deletion and [to]
  /// untracked. Call it while filling the status, before it is read.
  void addMove(String from, String to) {
    final index = unstaged.indexOf(from);
    if (index < 0 || unstagedKinds[from] != GitFileStatus.deleted) return;
    if (!untracked.remove(to)) return;
    unstaged[index] = to;
    unstagedKinds
      ..remove(from)
      ..[to] = GitFileStatus.renamed;
    unstagedMovedFrom[to] = from;
    _lookups = null;
  }

  /// Where the file at [path] was in HEAD before it moved there, following
  /// an unstaged move from the index and a staged one from HEAD before it;
  /// null when it didn't move.
  String? headPathOf(String path) {
    final indexPath = unstagedMovedFrom[path] ?? path;
    final headPath = stagedMovedFrom[indexPath] ?? indexPath;
    return headPath == path ? null : headPath;
  }

  /// Status of the file at [relativePath] (relative to the repository root);
  /// a conflict takes precedence, then staged changes over unstaged ones.
  GitFileStatus statusOf(String relativePath) {
    final sets = _sets;
    if (sets.conflicted.contains(relativePath)) return GitFileStatus.updated;
    if (sets.staged.contains(relativePath)) {
      return stagedKinds[relativePath] ?? GitFileStatus.added;
    }
    if (sets.unstaged.contains(relativePath)) {
      return unstagedKinds[relativePath] ?? GitFileStatus.modified;
    }
    if (sets.untracked.contains(relativePath)) return GitFileStatus.untracked;
    return GitFileStatus.clean;
  }

  /// Every file changed since the last commit, by repository path, the
  /// paths moved files left included.
  Set<String> get changedPaths => {
    ...conflicted,
    ...staged,
    ...unstaged,
    ...untracked,
    ...stagedMovedFrom.values,
    ...unstagedMovedFrom.values,
  };

  /// Number of distinct files with conflicts, staged, unstaged or
  /// untracked changes.
  int get changedFileCount {
    final sets = _sets;
    return {
      ...sets.conflicted,
      ...sets.staged,
      ...sets.unstaged,
      ...sets.untracked,
    }.length;
  }

  /// Whether any conflicts, tracked or untracked changes are present.
  bool get hasChanges =>
      hasConflicts ||
      staged.isNotEmpty ||
      unstaged.isNotEmpty ||
      untracked.isNotEmpty;

  /// Whether a merge conflict remains to resolve, which no commit may
  /// leave behind.
  bool get hasConflicts => conflicted.isNotEmpty;

  /// Whether the work tree may hold a move git can pair: a tracked file
  /// deleted and an untracked one to pair it with.
  bool get mayHaveMoves =>
      untracked.isNotEmpty &&
      unstagedKinds.containsValue(GitFileStatus.deleted);
}
