import 'package:fide/models/project_paths.dart';

/// A place in the project's code: a file and a 1-based line in it, and a
/// column when one matters, shared by every model pointing at one (a
/// search match, a finding, a coverage gap, a declaration).
class SourceLocation implements Comparable<SourceLocation> {
  /// Creates the location at 1-based [line] and [column] of the file at
  /// [path].
  const SourceLocation(this.path, this.line, {this.column = 1});

  /// 1-based column in the line; 1, its start, when only the line matters.
  final int column;

  /// 1-based line in the file.
  final int line;

  /// Path of the file, absolute or project-relative as its model says.
  final String path;

  /// Orders locations by file, then line, then column, as lists of
  /// findings read.
  @override
  int compareTo(SourceLocation other) {
    final byPath = path.compareTo(other.path);
    if (byPath != 0) return byPath;
    final byLine = line.compareTo(other.line);
    return byLine != 0 ? byLine : column.compareTo(other.column);
  }

  /// This place as tools print it for the project at [root]:
  /// `lib/a.dart:12`, its path relative to [root], then
  /// `lib/a.dart:12:5` with [withColumn].
  String shownIn(String root, {bool withColumn = false}) => [
    ProjectPaths(root).relativeOf(path),
    line,
    if (withColumn) column,
  ].join(':');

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
