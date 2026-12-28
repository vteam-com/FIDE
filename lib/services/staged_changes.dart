import 'dart:isolate';

import 'package:fide/models/diff_row.dart';
import 'package:fide/models/diff_type.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/line_diff.dart';

/// Which changes of a file, between its committed text and the editor's,
/// are staged, and the text to stage so one more or one less is.
///
/// The staged text sits between the two others: a change is staged once
/// none of its lines differ between the staged text and the editor's, so
/// staging it writes the editor's lines there and unstaging it the
/// committed ones, every other change left as it is.
class StagedChanges {
  StagedChanges._(this._staged, this._toStage, this._toUnstage);

  /// Compares [staged], a file's staged text, with its [committed] text
  /// and the [modified] one.
  factory StagedChanges({
    required String committed,
    required String staged,
    required String modified,
  }) => StagedChanges._(
    staged,
    // Diffed in the direction the diff view diffs, so both find the same
    // changes, then turned around to edit the staged text
    _reversed(LineDiff.computeLines(staged, modified)),
    LineDiff.computeLines(committed, staged),
  );

  /// The [StagedChanges] of the three texts, compared in a background
  /// isolate when they are long, as the diff view does.
  static Future<StagedChanges> compare({
    required String committed,
    required String staged,
    required String modified,
  }) async {
    StagedChanges compare() =>
        StagedChanges(committed: committed, staged: staged, modified: modified);
    return committed.length + staged.length + modified.length <=
            LineDiff.maxInlineDiffLength
        ? compare()
        : Isolate.run(compare);
  }

  final String _staged;

  /// The diff from the editor's text to the staged one.
  final List<DiffRow> _toStage;

  /// The diff from the committed text to the staged one.
  final List<DiffRow> _toUnstage;

  /// Whether the change starting at row [start] of [rows], the diff from
  /// the committed text to the editor's, is wholly staged.
  bool isStaged(List<DiffRow> rows, int start) =>
      _touching(_toStage, _linesOf(rows, start, (row) => row.newLine)).isEmpty;

  /// The text to stage so the change starting at row [start] of [rows],
  /// as [isStaged] takes them, is staged.
  String staging(List<DiffRow> rows, int start) =>
      _taking(_toStage, _linesOf(rows, start, (row) => row.newLine));

  /// The text to stage so the change starting at row [start] of [rows],
  /// as [isStaged] takes them, no longer is.
  String unstaging(List<DiffRow> rows, int start) =>
      _taking(_toUnstage, _linesOf(rows, start, (row) => row.oldLine));

  /// The staged text with the changes of [rows], a diff to it, touching
  /// [lines] put back as the other side has them.
  String _taking(List<DiffRow> rows, ({int start, int end}) lines) =>
      TextEdit.applyAll(_staged, [
        for (final start in _touching(rows, lines))
          LineDiff.discardChange(rows, start),
      ]);

  /// Where the changes of [rows] touching [lines] of its original side
  /// start.
  static List<int> _touching(
    List<DiffRow> rows,
    ({int start, int end}) lines,
  ) => [
    for (final start in LineDiff.changeStarts(rows))
      if (_touch(_linesOf(rows, start, (row) => row.oldLine), lines)) start,
  ];

  /// Whether [a] and [b] share a line, or one, holding none, sits in or at
  /// an end of the other.
  static bool _touch(({int start, int end}) a, ({int start, int end}) b) =>
      a.start == a.end || b.start == b.end
      ? a.start <= b.end && b.start <= a.end
      : a.start < b.end && b.start < a.end;

  /// The lines the change starting at row [start] of [rows] spans on the
  /// side [numberOf] reads, from 0, the end left out: none, where they
  /// would be, when the side has no line of the change.
  static ({int start, int end}) _linesOf(
    List<DiffRow> rows,
    int start,
    String Function(DiffRow row) numberOf,
  ) {
    bool isOnSide(DiffRow row) => numberOf(row).isNotEmpty;
    final first = rows.take(start).where(isOnSide).length;
    final count = rows
        .skip(start)
        .takeWhile((row) => row.type != DiffType.equal)
        .where(isOnSide)
        .length;
    return (start: first, end: first + count);
  }

  /// [rows] as the diff from their modified side to their original one.
  static List<DiffRow> _reversed(List<DiffRow> rows) => [
    for (final row in rows)
      DiffRow(
        oldLine: row.newLine,
        oldContent: row.newContent,
        newLine: row.oldLine,
        newContent: row.oldContent,
        type: switch (row.type) {
          DiffType.addition => DiffType.deletion,
          DiffType.deletion => DiffType.addition,
          final type => type,
        },
        oldChanges: row.newChanges,
        newChanges: row.oldChanges,
      ),
  ];
}
