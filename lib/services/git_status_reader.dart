import 'package:fide/models/git_repo_location.dart';
import 'package:fide/models/git_status.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:fide/services/git_moves.dart';
import 'package:fide/services/git_porcelain.dart';
import 'package:fide/services/git_runner.dart';

/// Reads where a repository is and the status of its work tree.
class GitStatusReader {
  /// Creates a reader running git through [_git], pairing moves in a copy
  /// of the index made with [entries].
  GitStatusReader(
    this._git, {
    FileEntryService entries = const FileEntryService(),
  }) : _moves = GitMoves(_git, entries);

  final GitRunner _git;
  final GitMoves _moves;

  /// Whether [path] is inside a Git repository.
  Future<bool> isRepository(String path) =>
      _git.succeeds(path, ['rev-parse', '--git-dir']);

  /// Where the folder [path] sits in its repository; null when it isn't
  /// in one.
  Future<GitRepoLocation?> repoLocation(String path) async {
    final output = await _git.outputOf(path, [
      'rev-parse',
      '--show-toplevel',
      '--show-prefix',
    ]);
    return switch (output?.split('\n')) {
      [final root, final prefix, ...] => GitRepoLocation(
        root: root,
        prefix: prefix,
      ),
      _ => null,
    };
  }

  /// The top folder of the repository holding the folder [path], which Git
  /// lists paths from and may sit above it, as in a monorepo; [path] when
  /// it is in none.
  Future<String> topOf(String path) async =>
      (await repoLocation(path))?.topAbove(path) ?? path;

  /// The work tree's porcelain status, its files grouped into staged,
  /// unstaged, untracked and conflicted ones.
  ///
  /// A wholly new folder's files are listed one by one, as git would add
  /// them: git walks the folder itself, leaving out what `.gitignore`
  /// ignores, such as a new package's `build/` and `.dart_tool/`.
  ///
  /// A file moved without git, deleted at one path and untracked at
  /// another, is one unstaged rename when git finds the two alike, as it
  /// does once both are staged.
  ///
  /// Throws a [GitException] when git fails.
  Future<GitStatus> status(String path) async {
    final result = await _git.checked(path, [
      'status',
      '--porcelain',
      '--untracked-files=all',
    ]);
    final status = GitStatus(staged: [], unstaged: [], untracked: []);
    for (final entry in GitPorcelain.parseStatus(result.stdout.toString())) {
      GitPorcelain.classify(
        entry.code,
        entry.path,
        status,
        movedFrom: entry.movedFrom,
      );
    }
    if (status.mayHaveMoves) {
      final moves = await _moves.movesIn(path);
      status.unstagedMoveStats.addAll(moves);
      for (final MapEntry(key: to, value: stats) in moves.entries) {
        status.addMove(stats.movedFrom!, to);
      }
    }
    return status;
  }
}
