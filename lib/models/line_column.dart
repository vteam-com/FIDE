/// A place in a text: a 1-based line and a 1-based column in it, such as
/// the editor's caret or where an edited widget starts.
class LineColumn {
  /// Creates the place at 1-based [line] and [column].
  const LineColumn(this.line, this.column);

  /// 1-based column in the line.
  final int column;

  /// 1-based line in the text.
  final int line;

  @override
  int get hashCode => Object.hash(line, column);

  @override
  bool operator ==(Object other) =>
      other is LineColumn && other.line == line && other.column == column;

  @override
  String toString() => '$line:$column';
}
