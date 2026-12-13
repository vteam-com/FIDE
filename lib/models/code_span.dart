/// A Markdown code span, `` `text` ``, and where it is in its document.
class CodeSpan {
  /// Creates the span holding [text], from offset [start] to [end], its
  /// backticks included.
  const CodeSpan(this.text, this.start, this.end);

  /// The code between its backticks.
  final String text;

  /// The offset of its opening backtick.
  final int start;

  /// The offset just past its closing backtick.
  final int end;
}
