import 'dart:io';

import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:fide/services/git_runner.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

/// Finds the files of a work tree git pairs as moved: a file deleted at
/// one path and one untracked at another, alike, which git only pairs once
/// both are staged.
class GitMoves {
  /// Creates a finder running git through [_git] and copying the index
  /// with [_entries].
  const GitMoves(this._git, this._entries);

  static final Logger _logger = Logger('GitMoves');

  /// The variable naming the index file git reads and writes.
  static const String _indexFileVariable = 'GIT_INDEX_FILE';

  /// Name of the temporary folder holding the copy of the index that
  /// [movesIn] pairs moves in.
  static const String _movesIndexFolder = 'fide_git_moves_';

  /// The pathspec of the whole repository, wherever git runs in it.
  static const String _wholeRepository = ':/';

  final GitRunner _git;
  final FileEntryService _entries;

  /// The files of the work tree of the repository at [path] git pairs as
  /// moved, with their line counts, by new path: a deleted file and an
  /// untracked one alike, compared with the index, or with [base] such as
  /// `HEAD` when given. Empty when git fails or the index can't be copied.
  ///
  /// Git only pairs files it tracks, so it runs on a copy of the index
  /// where the untracked files are added intent-to-add, which records no
  /// content and leaves the real index as it is.
  Future<Map<String, GitDiffStats>> movesIn(
    String path, {
    List<String> base = const [],
  }) async {
    final index = await _git.outputOf(path, [
      'rev-parse',
      '--git-path',
      DataKeys.index,
    ]);
    if (index == null) return const {};
    final indexFile = p.join(path, index.trim());
    if (!_entries.exists(indexFile)) return const {};
    String? folder;
    try {
      folder = await _entries.createTempFolder(_movesIndexFolder);
      final copy = p.join(folder, DataKeys.index);
      await _entries.copy(indexFile, copy);
      return await _pairedIn(path, {_indexFileVariable: copy}, base);
    } on FileSystemException catch (e) {
      // Moves are a bonus: without a copy of the index, none are paired
      _logger.fine('No copy of the index to pair moves in: $e');
      return const {};
    } finally {
      if (folder != null) await _deleteFolder(folder);
    }
  }

  /// Deletes the temporary [folder], left for the system to clear with its
  /// other temporary files when it can't be.
  Future<void> _deleteFolder(String folder) async {
    try {
      await _entries.delete(folder, isDirectory: true);
    } on FileSystemException catch (e) {
      _logger.fine('Temporary index copy left behind: $e');
    }
  }

  /// The moves git pairs in the repository at [path] once its untracked
  /// files are added intent-to-add to the index [environment] names,
  /// compared with [base].
  Future<Map<String, GitDiffStats>> _pairedIn(
    String path,
    Map<String, String> environment,
    List<String> base,
  ) async {
    final added = await _git.outputOf(path, [
      DataKeys.add,
      '--intent-to-add',
      '--ignore-removal',
      _wholeRepository,
    ], environment: environment);
    if (added == null) return const {};
    final output = await _git.outputOf(path, [
      DataKeys.diff,
      ...base,
      '-M',
      '--numstat',
      '-z',
    ], environment: environment);
    return {
      for (final MapEntry(key: file, value: stats) in GitDiffStats.parseNumstat(
        output ?? '',
        recordSeparator: GitRunner.nul,
      ).entries)
        if (stats.movedFrom != null) file: stats,
    };
  }
}
