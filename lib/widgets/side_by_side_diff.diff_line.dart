part of 'side_by_side_diff.dart';

/// One row of a side-by-side diff: a line of the original, of the modified
/// version, or of both.
class DiffLine {
  /// Creates a diff row; [oldChanges] and [newChanges] mark the characters
  /// changed in a [DiffType.modification].
  DiffLine({
    required this.oldLine,
    required this.oldContent,
    required this.newLine,
    required this.newContent,
    required this.type,
    this.oldChanges = const [],
    this.newChanges = const [],
  });

  /// The text of the line in the original version, empty when added.
  final String oldContent;

  /// Character ranges of [oldContent] deleted, in a modified line.
  final List<TextRange> oldChanges;

  /// The original version's line number, empty when added.
  final String oldLine;

  /// The text of the line in the modified version, empty when deleted.
  final String newContent;

  /// Character ranges of [newContent] inserted, in a modified line.
  final List<TextRange> newChanges;

  /// The modified version's line number, empty when deleted.
  final String newLine;

  /// Whether the line is unchanged, added, deleted or modified.
  final DiffType type;

  /// Both sides of a modified line, each counting the characters in common.
  static const int _sides = 2;

  /// Least share of characters two lines must have in common to show as
  /// one modified line instead of a deleted and an added one.
  static const double minSimilarity = 0.5;

  /// How many added lines past the last one paired a deleted line is
  /// compared with, so a large change isn't diffed line against line.
  static const int maxPairLookahead = 8;

  /// [lines] with each deleted line followed, in the same change, by an
  /// added line it resembles merged into one modified row, its changed
  /// characters marked on each side.
  static List<DiffLine> pairModified(List<DiffLine> lines) {
    final result = <DiffLine>[];
    var i = 0;
    while (i < lines.length) {
      if (lines[i].type == DiffType.equal) {
        result.add(lines[i++]);
        continue;
      }
      final deleted = <DiffLine>[];
      final added = <DiffLine>[];
      while (i < lines.length && lines[i].type != DiffType.equal) {
        (lines[i].type == DiffType.deletion ? deleted : added).add(lines[i]);
        i++;
      }
      result.addAll(_pairChange(deleted, added));
    }
    return result;
  }

  /// The rows of one change: each deleted line paired, in order, with the
  /// next added line it resembles, within [maxPairLookahead]; lines left unpaired stay where they
  /// fall, deletions before the additions after them.
  static List<DiffLine> _pairChange(
    List<DiffLine> deleted,
    List<DiffLine> added,
  ) {
    final rows = <DiffLine>[];
    var next = 0;
    for (final old in deleted) {
      DiffLine? merged;
      var match = next;
      final end = (next + maxPairLookahead).clamp(0, added.length);
      for (; match < end; match++) {
        merged = _merge(old, added[match]);
        if (merged != null) break;
      }
      if (merged == null) {
        rows.add(old);
        continue;
      }
      rows.addAll(added.sublist(next, match));
      rows.add(merged);
      next = match + 1;
    }
    rows.addAll(added.sublist(next));
    return rows;
  }

  /// [old] and [added] as one modified row, or null when they share less
  /// than [minSimilarity] of their characters.
  static DiffLine? _merge(DiffLine old, DiffLine added) {
    final a = old.oldContent;
    final b = added.newContent;
    final total = a.length + b.length;
    if (total == 0) return null;
    final diffs = DiffMatchPatch().diff(a, b);
    DiffMatchPatch().diffCleanupSemantic(diffs);
    final oldChanges = <TextRange>[];
    final newChanges = <TextRange>[];
    var common = 0;
    var oldAt = 0;
    var newAt = 0;
    for (final d in diffs) {
      final length = d.text.length;
      if (d.operation == DIFF_DELETE) {
        oldChanges.add(TextRange(start: oldAt, end: oldAt + length));
        oldAt += length;
      } else if (d.operation == DIFF_INSERT) {
        newChanges.add(TextRange(start: newAt, end: newAt + length));
        newAt += length;
      } else {
        common += length;
        oldAt += length;
        newAt += length;
      }
    }
    if (common * _sides / total < minSimilarity) return null;
    return DiffLine(
      oldLine: old.oldLine,
      oldContent: a,
      newLine: added.newLine,
      newContent: b,
      type: DiffType.modification,
      oldChanges: oldChanges,
      newChanges: newChanges,
    );
  }
}
