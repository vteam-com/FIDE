/// A place in the project's code: a file and a 1-based line in it, and a
/// column when one matters, shared by every model pointing at one (a
/// search match, a finding, a coverage gap, a declaration).
class SourceLocation {
  /// Creates the location at 1-based [line] and [column] of the file at
  /// [path].
  const SourceLocation(this.path, this.line, {this.column = 1});

  /// 1-based column in the line; 1, its start, when only the line matters.
  final int column;

  /// 1-based line in the file.
  final int line;

  /// Path of the file, absolute or project-relative as its model says.
  final String path;

  @override
  int get hashCode => Object.hash(path, line, column);

  @override
  bool operator ==(Object other) =>
      other is SourceLocation &&
      other.path == path &&
      other.line == line &&
      other.column == column;

  @override
  String toString() => '$path:$line';
}
