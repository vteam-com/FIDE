import 'package:fide/models/git_commit.dart';
import 'package:fide/models/git_file_status.dart';
import 'package:fide/models/git_status.dart';
import 'package:fide/models/git_sync_counts.dart';
import 'package:fide/models/tool_version.dart';

/// One entry of `git status --porcelain`: its two-letter status [code],
/// the [path] the change lives at and, for a rename, the path [movedFrom].
typedef GitStatusEntry = ({String code, String path, String? movedFrom});

/// Parsers of Git's machine-readable output: text in, models out, with
/// no process or disk access, so they are tested from strings.
abstract final class GitPorcelain {
  /// Fields of `git rev-list --left-right --count`: ahead, then behind.
  static const int _syncCountFields = 2;

  /// Tab-separated fields of a `git log` line as [parseCommit] reads it:
  /// hash, time, author, subject.
  static const int _commitFields = 4;

  /// Index of the author among a `git log` line's fields.
  static const int _commitAuthorField = 2;

  /// Paths following the status of a rename or copy in `--name-status -z`
  /// output: the old one, then the new one.
  static const int _movePaths = 2;

  /// Letters of a porcelain status code: the index's, then the work tree's.
  static const int _statusCodeLength = 2;

  /// Where a porcelain status line's path starts, after its code and a
  /// space.
  static const int _statusPathStart = _statusCodeLength + 1;

  /// Porcelain separator between the old and new path of a rename or copy.
  static const String _renameArrow = ' -> ';

  /// Porcelain status letter of an untracked file.
  static const String _untrackedLetter = '?';

  /// Porcelain status letter of an unchanged side.
  static const String _unchangedLetter = ' ';

  /// Porcelain status letter of a renamed file.
  static const String _renamedLetter = 'R';

  /// Porcelain status letter of a copied file.
  static const String _copiedLetter = 'C';

  /// Porcelain status letter of a side updated but unmerged.
  static const String _unmergedLetter = 'U';

  /// The status codes of an unmerged path, a merge conflict, as `git
  /// status` documents them: both deleted, added by us, deleted by them,
  /// added by them, deleted by us, both added, both modified.
  static const Set<String> _unmergedCodes = {
    'DD',
    'AU',
    'UD',
    'UA',
    'DU',
    'AA',
    'UU',
  };

  /// What `git --version` prints before the version number.
  static const String _versionPrefix = 'git version';

  /// The entries of `git status --porcelain` [output]; a rename or copy
  /// lists `old -> new` and is reported at the new path, with the old one
  /// as its `movedFrom`, and a wholly new directory keeps its trailing
  /// slash, as git prints it.
  static List<GitStatusEntry> parseStatus(String output) {
    final entries = <GitStatusEntry>[];
    for (final line in output.split('\n')) {
      if (line.length < _statusPathStart) continue;
      final code = line.substring(0, _statusCodeLength);
      final paths = line.substring(_statusPathStart).split(_renameArrow);
      entries.add((
        code: code,
        path: paths.last,
        movedFrom: paths.length > 1 ? paths.first : null,
      ));
    }
    return entries;
  }

  /// How each file changed in `git show --name-status -z` [output], keyed
  /// by its path: a rename or copy, whose status (`R100`) is followed by
  /// its old and new paths, at the new one.
  static Map<String, GitFileStatus> parseNameStatus(String output) {
    final records = output.split('\x00');
    final kinds = <String, GitFileStatus>{};
    var i = 0;
    while (i + 1 < records.length) {
      final status = records[i];
      if (status.isEmpty) break;
      final kind = kindOf(status[0]);
      final pathCount =
          kind == GitFileStatus.renamed || kind == GitFileStatus.copied
          ? _movePaths
          : 1;
      if (i + pathCount >= records.length) break;
      kinds[records[i + pathCount]] = kind;
      i += pathCount + 1;
    }
    return kinds;
  }

  /// Whether the two-letter porcelain [code] is that of a merge conflict,
  /// read from the pair, as `AA` or `DD` are conflicts though their letters
  /// alone read as an addition or a deletion.
  static bool isConflict(String code) => _unmergedCodes.contains(code);

  /// Files the porcelain entry for [file] with two-letter [code] into the
  /// conflicted, staged, unstaged and untracked lists of [into], a rename
  /// or copy with where it [movedFrom]; a conflict is listed once, among
  /// the conflicts only.
  static void classify(
    String code,
    String file,
    GitStatus into, {
    String? movedFrom,
  }) {
    if (code[0] == _untrackedLetter) {
      into.untracked.add(file);
      return;
    }
    if (isConflict(code)) {
      into.conflicted.add(file);
      return;
    }
    for (final (letter, files, kinds, origins) in [
      (code[0], into.staged, into.stagedKinds, into.stagedMovedFrom),
      (code[1], into.unstaged, into.unstagedKinds, into.unstagedMovedFrom),
    ]) {
      if (letter == _unchangedLetter) continue;
      files.add(file);
      kinds[file] = kindOf(letter);
      if ((letter == _renamedLetter || letter == _copiedLetter) &&
          movedFrom != null) {
        origins[file] = movedFrom;
      }
    }
  }

  /// The change a porcelain status [letter] stands for: added, deleted,
  /// renamed, copied, updated but unmerged, or modified for everything
  /// else (edits, type changes).
  static GitFileStatus kindOf(String letter) => switch (letter) {
    'A' => GitFileStatus.added,
    'D' => GitFileStatus.deleted,
    _renamedLetter => GitFileStatus.renamed,
    _copiedLetter => GitFileStatus.copied,
    _unmergedLetter => GitFileStatus.updated,
    _ => GitFileStatus.modified,
  };

  /// Parses a `hash<TAB>unix time<TAB>author<TAB>subject` log [line], flagging the
  /// commit unpushed when [unpushed] holds its hash; null when the line
  /// doesn't have that shape.
  static GitCommit? parseCommit(String line, Set<String> unpushed) {
    final fields = line.split('\t');
    if (fields.length < _commitFields) return null;
    final seconds = int.tryParse(fields[1]);
    if (seconds == null) return null;
    final hash = fields.first;
    return GitCommit(
      hash: hash,
      author: fields[_commitAuthorField],
      // A subject may itself hold tabs
      message: fields.skip(_commitFields - 1).join('\t'),
      date: DateTime.fromMillisecondsSinceEpoch(
        seconds * Duration.millisecondsPerSecond,
      ),
      isUnpushed: unpushed.contains(hash),
    );
  }

  /// The ahead and behind counts of `git rev-list --left-right --count`
  /// [output]; both zero when it doesn't hold two numbers, as for a branch
  /// without upstream.
  static GitSyncCounts parseSyncCounts(String? output) {
    final counts = output?.trim().split(RegExp(r'\s+'));
    if (counts == null || counts.length != _syncCountFields) {
      return GitSyncCounts.none;
    }
    return GitSyncCounts(
      ahead: int.tryParse(counts.first) ?? 0,
      behind: int.tryParse(counts.last) ?? 0,
    );
  }

  /// The version number in `git --version` [output], e.g. `2.39.3`; null
  /// when the output doesn't hold one.
  static String? parseVersion(String output) =>
      versionAfter(_versionPrefix, output);
}
