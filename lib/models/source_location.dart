/// A place in the project's code: a file and a 1-based line in it, shared by
/// every model pointing at one (a search match, a finding, a coverage gap).
class SourceLocation {
  /// Creates the location at 1-based [line] of the file at [path].
  const SourceLocation(this.path, this.line);

  /// 1-based line in the file.
  final int line;

  /// Path of the file, absolute or project-relative as its model says.
  final String path;

  @override
  int get hashCode => Object.hash(path, line);

  @override
  bool operator ==(Object other) =>
      other is SourceLocation && other.path == path && other.line == line;

  @override
  String toString() => '$path:$line';
}
