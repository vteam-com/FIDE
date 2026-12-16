import 'package:fide/constants/core_constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/git_change_stats.dart';
import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/models/git_head_changes.dart';
import 'package:fide/models/git_repo_location.dart';
import 'package:fide/models/git_status.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:fide/services/git_moves.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/untracked_line_counter.dart';
import 'package:path/path.dart' as p;

/// Counts the lines a repository's changes add and remove, per file: for
/// the Git panel's lists and the editor's tabs.
class GitDiffStatsReader {
  /// Creates a counter running git through [_git], pairing moves in a
  /// copy of the index made with [entries] and counting untracked files'
  /// lines with [lineCounter], by default one reading them with [reader]
  /// and [entries].
  GitDiffStatsReader(
    this._git, {
    FileContentReader reader = const FileContentReader(),
    FileEntryService entries = const FileEntryService(),
    UntrackedLineCounter? lineCounter,
  }) : _moves = GitMoves(_git, entries),
       _lineCounter =
           lineCounter ??
           UntrackedLineCounter(reader: reader, entries: entries);

  /// What a tracked file's changes compare against: HEAD, or the index
  /// before the first commit, when there is no HEAD.
  static const List<List<String>> _headBases = [
    [DataKeys.head],
    ['--cached'],
  ];

  /// Most untracked files counted at once.
  static const int _countBatch = AppMetric.gitLineCountBatch;

  final GitRunner _git;
  final GitMoves _moves;
  final UntrackedLineCounter _lineCounter;

  /// Line counts of a tracked file without changes.
  static GitDiffStats get _noChanges =>
      GitDiffStats(added: 0, removed: 0, isNewFile: false);

  /// Added/removed line counts of every changed file in [status], keyed by
  /// repository-relative path: [GitChangeStats.staged] compares the index
  /// to HEAD, [GitChangeStats.unstaged] the working copy to the index,
  /// with untracked files counted as wholly added. A renamed file, staged
  /// or not, counts the lines changed since the file it moved from.
  Future<GitChangeStats> changeStats(
    String projectPath,
    GitStatus status,
  ) async {
    final (staged, unstaged, untracked) = await (
      _numstat(projectPath, cached: true),
      _numstat(projectPath, cached: false),
      _untrackedStats(projectPath, status.untracked),
    ).wait;
    unstaged.addAll(untracked);
    // The moves the status paired, counted then
    unstaged.addAll(status.unstagedMoveStats);
    return GitChangeStats(staged: staged, unstaged: unstaged);
  }

  /// Added/removed line counts against HEAD of the absolute [filePath],
  /// in the folder at [location], from its repository's [changes]; an
  /// untracked file counts as wholly added, unless git pairs it with the
  /// file it moved from.
  Future<GitDiffStats> diffStatsIn(
    GitHeadChanges changes,
    GitRepoLocation location,
    String filePath,
  ) async {
    final repoPath = location.pathOf(p.basename(filePath));
    final stats = changes.stats[repoPath];
    if (stats?.movedFrom == null && changes.isUntracked(repoPath)) {
      return _newFileStats(filePath);
    }
    return stats ?? _noChanges;
  }

  /// The changes of the working copy of the repository at [root] against
  /// HEAD, for every file at once; nothing changed when git fails.
  Future<GitHeadChanges> headChanges(String root) async {
    final untracked = await _git.outputOf(root, [
      'ls-files',
      '--others',
      '--directory',
      '-z',
    ]);
    final untrackedPaths = GitRunner.records(untracked);
    for (final base in _headBases) {
      final output = await _git.outputOf(root, [
        DataKeys.diff,
        ...base,
        '--numstat',
        '-z',
      ]);
      if (output == null) continue;
      final stats = GitDiffStats.parseNumstat(
        output,
        recordSeparator: GitRunner.nul,
      );
      // A file moved without git: deleted at one path, untracked at another
      if (untrackedPaths.isNotEmpty && stats.values.any((s) => s.mayBeGone)) {
        stats.addAll(await _moves.movesIn(root, base: base));
      }
      return GitHeadChanges(stats: stats, untracked: untrackedPaths);
    }
    return GitHeadChanges(stats: const {}, untracked: untrackedPaths);
  }

  /// Line counts of the untracked [files] of the project at
  /// [projectPath], by repository-relative path, counted
  /// [_countBatch] at a time.
  Future<Map<String, GitDiffStats>> _untrackedStats(
    String projectPath,
    List<String> files,
  ) async {
    final stats = <String, GitDiffStats>{};
    for (var start = 0; start < files.length; start += _countBatch) {
      final batch = files.skip(start).take(_countBatch).toList();
      final counted = await [
        for (final file in batch) _newFileStats(p.join(projectPath, file)),
      ].wait;
      stats.addAll(Map.fromIterables(batch, counted));
    }
    return stats;
  }

  /// Counts every line of the untracked file at [filePath] as added, as
  /// the [UntrackedLineCounter] counts them.
  Future<GitDiffStats> _newFileStats(String filePath) async => GitDiffStats(
    added: await _lineCounter.linesOf(filePath),
    removed: 0,
    isNewFile: true,
  );

  /// Parses `git diff --numstat` of the index ([cached]) or the working
  /// copy into line counts per file, a rename's at its new path; empty
  /// when git fails.
  Future<Map<String, GitDiffStats>> _numstat(
    String path, {
    required bool cached,
  }) async {
    final output = await _git.outputOf(path, [
      DataKeys.diff,
      if (cached) '--cached',
      '--numstat',
      '-z',
    ]);
    return GitDiffStats.parseNumstat(
      output ?? '',
      recordSeparator: GitRunner.nul,
    );
  }
}
