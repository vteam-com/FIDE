import 'package:fide/models/diff_type.dart';
import 'package:flutter/painting.dart';

/// One row of a side-by-side diff, as `LineDiff` computes it: a line of
/// the original, of the modified version, or of both.
class DiffRow {
  /// Creates a diff row; [oldChanges] and [newChanges] mark the characters
  /// changed in a [DiffType.modification].
  const DiffRow({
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
}
