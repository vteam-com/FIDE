import 'dart:isolate';

import 'package:diff_match_patch/diff_match_patch.dart';
import 'package:fide/models/diff_row.dart';
import 'package:fide/models/diff_type.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:flutter/painting.dart';

/// Compares two versions of a text line by line, as the side-by-side diff
/// shows them: one [DiffRow] per unchanged, deleted, added or modified
/// line, a line edited in place paired into one modified row, its changed
/// characters marked.
abstract final class LineDiff {
  /// Character code of the first encoded line; 0 is skipped because some
  /// tools treat the null character as a string terminator.
  static const int _firstLineCode = 1;

  /// Highest character code a line is encoded as: one UTF-16 code unit.
  static const int _lastLineCode = 0xFFFF;

  /// How many distinct lines can be encoded, one character each.
  static const int _maxDistinctLines =
      _lastLineCode - _firstLineCode + 1 - _surrogateCount;

  /// How many UTF-16 surrogate codes there are, from [_surrogatesStart].
  static const int _surrogateCount = 0x800;

  /// First UTF-16 surrogate code, skipped when encoding lines since a lone
  /// surrogate isn't a character.
  static const int _surrogatesStart = 0xD800;

  /// Combined length, in characters, of texts diffed right away; longer
  /// ones are diffed in a background isolate, so the UI never waits.
  static const int maxInlineDiffLength = 20000;

  /// Whether [texts] are short enough together to diff right away.
  static bool isInline(List<String> texts) =>
      texts.fold(0, (sum, text) => sum + text.length) <= maxInlineDiffLength;

  /// Indexes in [lines] where each change starts: a deleted or added line
  /// that follows an unchanged line or the start of the text.
  static List<int> changeStarts(List<DiffRow> lines) => [
    for (var i = 0; i < lines.length; i++)
      if (lines[i].type != DiffType.equal &&
          (i == 0 || lines[i - 1].type == DiffType.equal))
        i,
  ];

  /// The edit of the modified text putting the change starting at row
  /// [start] of [rows], as [changeStarts] finds it, back as the original
  /// has it: its added lines removed, its deleted lines written back, each
  /// modified line as it was; the other changes are left as they are.
  static TextEdit discardChange(List<DiffRow> rows, int start) {
    // Where the change's first modified line starts in the modified text
    var offset = 0;
    for (final row in rows.take(start)) {
      if (row.newLine.isNotEmpty) {
        offset += row.newContent.length + TextOffsets.newline.length;
      }
    }
    var end = start;
    while (end < rows.length && rows[end].type != DiffType.equal) {
      end++;
    }
    final change = rows.sublist(start, end);
    final added = [
      for (final row in change)
        if (row.newLine.isNotEmpty) row.newContent,
    ].join(TextOffsets.newline);
    final hasAdded = change.any((row) => row.newLine.isNotEmpty);
    final deleted = [
      for (final row in change)
        if (row.oldLine.isNotEmpty) row.oldContent,
    ].join(TextOffsets.newline);
    final hasDeleted = change.any((row) => row.oldLine.isNotEmpty);
    // An unchanged line follows the change, so its lines end with a break
    final hasLineAfter = end < rows.length;
    final addedEnd = offset + added.length;
    if (hasAdded && hasDeleted) {
      return TextEdit.range(offset, addedEnd, deleted);
    }
    if (hasAdded) {
      // The added lines go with the line break between them and the rest
      if (hasLineAfter) {
        return TextEdit.remove(offset, addedEnd + TextOffsets.newline.length);
      }
      return TextEdit.remove(
        offset == 0 ? 0 : offset - TextOffsets.newline.length,
        addedEnd,
      );
    }
    if (hasLineAfter || offset == 0) {
      return TextEdit.insert(
        offset,
        hasLineAfter ? '$deleted${TextOffsets.newline}' : deleted,
      );
    }
    // Deleted at the end: written back after the last line's break
    return TextEdit.insert(
      offset - TextOffsets.newline.length,
      '${TextOffsets.newline}$deleted',
    );
  }

  /// Compares [oldText] and [newText] line by line and returns one row per
  /// unchanged, deleted, added or modified line, numbered on each side: a
  /// line edited in place stays one row, its changed characters marked.
  ///
  /// Runs on the calling isolate; [computeLinesInBackground] doesn't.
  static List<DiffRow> computeLines(String oldText, String newText) {
    final oldLines = oldText.isEmpty
        ? <String>[]
        : oldText.split(TextOffsets.newline);
    final newLines = newText.split(TextOffsets.newline);

    final diffLines = <DiffRow>[];
    int oldLineNum = 1;
    int newLineNum = 1;
    void add(int operation, String line) {
      if (operation == DIFF_DELETE) {
        diffLines.add(
          DiffRow(
            oldLine: '${oldLineNum++}',
            oldContent: line,
            newLine: '',
            newContent: '',
            type: DiffType.deletion,
          ),
        );
      } else if (operation == DIFF_INSERT) {
        diffLines.add(
          DiffRow(
            oldLine: '',
            oldContent: '',
            newLine: '${newLineNum++}',
            newContent: line,
            type: DiffType.addition,
          ),
        );
      } else {
        diffLines.add(
          DiffRow(
            oldLine: '${oldLineNum++}',
            oldContent: line,
            newLine: '${newLineNum++}',
            newContent: line,
            type: DiffType.equal,
          ),
        );
      }
    }

    if ({...oldLines, ...newLines}.length > _maxDistinctLines) {
      // Too many distinct lines to encode: shown as all replaced
      for (final line in oldLines) {
        add(DIFF_DELETE, line);
      }
      for (final line in newLines) {
        add(DIFF_INSERT, line);
      }
      return diffLines;
    }

    // Encode each distinct line as one character so diff_match_patch
    // compares whole lines instead of the characters inside them.
    final codes = <String, int>{};
    String encode(List<String> lines) => String.fromCharCodes(
      lines.map(
        (line) => codes.putIfAbsent(line, () => _lineCode(codes.length)),
      ),
    );
    final encodedOld = encode(oldLines);
    final encodedNew = encode(newLines);
    final linesByCode = {for (final e in codes.entries) e.value: e.key};
    for (final diff in DiffMatchPatch().diff(encodedOld, encodedNew)) {
      for (final code in diff.text.codeUnits) {
        add(diff.operation, linesByCode[code]!);
      }
    }
    return pairModified(diffLines);
  }

  /// [computeLines] run in a background isolate, so diffing long texts
  /// doesn't hold up the UI.
  static Future<List<DiffRow>> computeLinesInBackground(
    String oldText,
    String newText,
  ) => Isolate.run(() => computeLines(oldText, newText));

  /// The character encoding the line first seen at [index]: one UTF-16
  /// code unit, skipping the surrogates.
  static int _lineCode(int index) {
    final code = index + _firstLineCode;
    return code < _surrogatesStart ? code : code + _surrogateCount;
  }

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
  static List<DiffRow> pairModified(List<DiffRow> lines) {
    final result = <DiffRow>[];
    var i = 0;
    while (i < lines.length) {
      if (lines[i].type == DiffType.equal) {
        result.add(lines[i++]);
        continue;
      }
      final deleted = <DiffRow>[];
      final added = <DiffRow>[];
      while (i < lines.length && lines[i].type != DiffType.equal) {
        (lines[i].type == DiffType.deletion ? deleted : added).add(lines[i]);
        i++;
      }
      result.addAll(_pairChange(deleted, added));
    }
    return result;
  }

  /// The rows of one change: each deleted line paired, in order, with the
  /// next added line it resembles, within [maxPairLookahead]; lines left unpaired stay where
  /// they fall, deletions before the additions after them.
  static List<DiffRow> _pairChange(List<DiffRow> deleted, List<DiffRow> added) {
    final rows = <DiffRow>[];
    var next = 0;
    for (final old in deleted) {
      DiffRow? merged;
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
  static DiffRow? _merge(DiffRow old, DiffRow added) {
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
    return DiffRow(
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
