import 'package:fide/models/line_column.dart';

/// Converts between character offsets in a text and 1-based line and
/// column positions; edits at offsets are `TextEdit`s.
class TextOffsets {
  /// The characters a code formatter adds, removes or moves: whitespace,
  /// and the commas it adds after or removes from a last argument.
  static const Set<String> _layout = {' ', '\t', '\r', '\n', ','};

  /// The line break of a text: what [positionOf] counts, a text is split
  /// into lines at and a file ends with.
  static const String newline = '\n';

  /// The offset just past the line break at or after [offset] in [text];
  /// its end when no line break follows.
  static int lineEndAfter(String text, int offset) {
    final lineBreak = lineEndOf(text, offset);
    return lineBreak == text.length ? lineBreak : lineBreak + 1;
  }

  /// The offset of the line break at or after [offset] in [text], ending
  /// its line; its end when no line break follows.
  static int lineEndOf(String text, int offset) {
    final lineBreak = text.indexOf(newline, offset);
    return lineBreak == -1 ? text.length : lineBreak;
  }

  /// The spaces and tabs starting the line [offset] is on in [text], up
  /// to [offset].
  static String indentOf(String text, int offset) {
    final line = text.substring(lineStartOf(text, offset), offset);
    return line.substring(0, line.length - line.trimLeft().length);
  }

  /// The offset of the start of the line [offset] is on in [text].
  static int lineStartOf(String text, int offset) =>
      offset == 0 ? 0 : text.lastIndexOf(newline, offset - 1) + 1;

  /// The offset in [formatted], [text] laid out again by a code formatter,
  /// of the code at [offset] in [text]: found by counting the characters
  /// before it that the formatter keeps, everything but [_layout].
  static int formattedOffset(String text, String formatted, int offset) {
    var kept = 0;
    for (var i = 0; i < offset && i < text.length; i++) {
      if (!_layout.contains(text[i])) kept++;
    }
    var at = 0;
    for (; at < formatted.length; at++) {
      if (_layout.contains(formatted[at])) continue;
      if (kept == 0) break;
      kept--;
    }
    return at;
  }

  /// The 1-based line and column of [offset] in [text]; offsets past the
  /// end count as the end.
  static LineColumn positionOf(String text, int offset) {
    final end = offset.clamp(0, text.length);
    var line = 1;
    var lastNewline = -1;
    for (
      var lineBreak = text.indexOf(newline);
      lineBreak != -1 && lineBreak < end;
      lineBreak = text.indexOf(newline, lineBreak + 1)
    ) {
      line++;
      lastNewline = lineBreak;
    }
    return LineColumn(line, end - lastNewline);
  }

  /// The offset of 1-based [line] and [column] in [text], with the column
  /// clamped to the line; null when [line] is out of range.
  static int? offsetOf(String text, int line, {int column = 1}) {
    final lines = text.split('\n');
    if (line < 1 || line > lines.length) return null;
    var offset = 0;
    for (final previous in lines.take(line - 1)) {
      offset += previous.length + 1;
    }
    return offset + (column - 1).clamp(0, lines[line - 1].length);
  }
}
