import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:flutter/foundation.dart';

part 'text_edit.overlapping_edits_exception.dart';

/// One replacement in a text: the [length] characters at [offset] become
/// [replacement]. The one text edit type of FIDE, applied by [applyAll].
@immutable
class TextEdit {
  /// Creates the replacement of the [length] characters at [offset] by
  /// [replacement].
  const TextEdit(this.offset, this.length, this.replacement);

  /// Creates the insertion of [text] at [offset].
  const TextEdit.insert(this.offset, String text)
    : length = 0,
      replacement = text;

  /// Creates the replacement of the text from [offset] to [end] by
  /// [replacement].
  const TextEdit.range(this.offset, int end, this.replacement)
    : length = end - offset;

  /// Creates the removal of the text from [offset] to [end].
  const TextEdit.remove(this.offset, int end)
    : length = end - offset,
      replacement = '';

  /// Creates the replacement, by [replacement], of the whole lines of
  /// [content] the text from [start] to [end] is on, through the line
  /// break ending the last; their removal when [replacement] is empty.
  factory TextEdit.wholeLines(
    String content,
    int start,
    int end, [
    String replacement = '',
  ]) => TextEdit.range(
    TextOffsets.lineStartOf(content, start),
    TextOffsets.lineEndAfter(content, end),
    replacement,
  );

  /// The line breaks ending a line and the blank line after it.
  static const int _blankLine = 2;

  /// The line break of a text.
  static const String _newline = '\n';

  /// Number of characters replaced.
  final int length;

  /// Offset of the first character replaced.
  final int offset;

  /// The text written instead.
  final String replacement;

  /// Offset just past the characters replaced.
  int get end => offset + length;

  /// Whether this edit and [other] change some of the same characters, or
  /// both insert at the same offset, so their order would matter.
  bool overlaps(TextEdit other) =>
      offset < other.end && other.offset < end ||
      offset == other.offset && (length == 0 || other.length == 0);

  /// This edit, cutting whole lines of [content], with the blank line
  /// after them too when one is before them, so the cut leaves one blank
  /// line, not two.
  TextEdit tidiedIn(String content) {
    final blankBefore =
        offset >= _blankLine &&
        content[offset - 1] == _newline &&
        content[offset - _blankLine] == _newline;
    final blankAfter = end < content.length && content[end] == _newline;
    return blankBefore && blankAfter
        ? TextEdit(offset, length + 1, replacement)
        : this;
  }

  /// [text] with every one of [edits] applied, in one pass: their offsets
  /// are those of [text], in any order; an edit given twice is made once.
  ///
  /// Throws an [OverlappingEditsException] when two edits overlap, as
  /// their outcome would depend on their order, refusing the fix with a
  /// reason people read, and a [RangeError] when one reaches outside the
  /// text.
  static String applyAll(String text, Iterable<TextEdit> edits) {
    final sorted = [...edits]
      ..sort(
        (a, b) =>
            a.offset != b.offset ? a.offset - b.offset : a.length - b.length,
      );
    final result = StringBuffer();
    var copied = 0;
    TextEdit? previous;
    for (final edit in sorted) {
      if (edit == previous) continue;
      if (previous != null && previous.overlaps(edit)) {
        throw OverlappingEditsException(previous, edit);
      }
      RangeError.checkValidRange(edit.offset, edit.end, text.length);
      result
        ..write(text.substring(copied, edit.offset))
        ..write(edit.replacement);
      copied = edit.end;
      previous = edit;
    }
    result.write(text.substring(copied));
    return result.toString();
  }

  @override
  int get hashCode => Object.hash(offset, length, replacement);

  @override
  bool operator ==(Object other) =>
      other is TextEdit &&
      other.offset == offset &&
      other.length == length &&
      other.replacement == replacement;

  @override
  String toString() => 'TextEdit($offset, $length, "$replacement")';
}
