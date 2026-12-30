part of 'code_edit_agent.dart';

/// Excerpts of a file's text around offsets, its lines split and its line
/// breaks found once however many excerpts are taken.
class FileExcerpts {
  /// Creates the excerpts of [_content].
  FileExcerpts(this._content) : _lines = const LineSplitter().convert(_content);

  /// The text excerpted.
  final String _content;

  /// Its lines.
  final List<String> _lines;

  /// Where its lines start, after each line break as
  /// [TextOffsets.positionOf] counts them.
  late final LineInfo _lineStarts = LineInfo([
    0,
    for (
      var at = _content.indexOf(TextOffsets.newline);
      at != -1;
      at = _content.indexOf(TextOffsets.newline, at + 1)
    )
      at + TextOffsets.newline.length,
  ]);

  /// [heading] then [parts], each on its own line, cut to
  /// [AppMetric.aiEditHintChars] as [TextTruncation.truncated] cuts it,
  /// the parts past the cut never taken.
  static String joinedWithin(String heading, Iterable<String> parts) {
    final text = StringBuffer(heading);
    var separator = '';
    for (final part in parts) {
      if (text.length > AppMetric.aiEditHintChars) break;
      text
        ..write(separator)
        ..write(part);
      separator = TextOffsets.newline;
    }
    return text.toString().truncated(AppMetric.aiEditHintChars);
  }

  /// The lines from the one holding [start] to the one holding [end], with
  /// [AppMetric.aiEditContextLines] more on each side, exactly as the file
  /// has them, under a heading numbering them from 1: what an edit made,
  /// or where a text is, so the model needn't read the file to see it.
  String of(int start, int end) {
    final first = (_lineOf(start) - AppMetric.aiEditContextLines).clamp(
      0,
      _lines.length,
    );
    final last = (_lineOf(end) + AppMetric.aiEditContextLines + 1).clamp(
      first,
      _lines.length,
    );
    return 'lines ${first + 1} to $last:\n'
        '${_lines.sublist(first, last).join('\n')}';
  }

  /// The 0-based line of [offset]: how many line breaks come before it.
  int _lineOf(int offset) =>
      _lineStarts.lineAt(offset.clamp(0, _content.length)) - 1;
}
