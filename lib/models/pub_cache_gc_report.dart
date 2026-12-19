import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// What `dart pub cache gc` would delete from the pub cache: the package
/// versions none of the projects pub knows of uses, and how much disk
/// they take.
class PubCacheGcReport {
  /// Creates the report of [paths], taking [bytes], kept for
  /// [activeProjects].
  const PubCacheGcReport({
    required this.paths,
    required this.bytes,
    required this.activeProjects,
  });

  /// How `dart pub cache gc --dry-run` lists each project whose packages
  /// it keeps.
  static const String _projectBullet = '* ';

  /// The files and folders it would delete, as absolute paths.
  final List<String> paths;

  /// The bytes they take.
  final int bytes;

  /// How many projects pub knows of, whose packages it keeps: a project
  /// it doesn't know of gets its packages again at its next `pub get`.
  final int activeProjects;

  /// The paths `dart pub cache gc --dry-run` printed in [output] it would
  /// delete: its lines holding an absolute path alone, the projects it
  /// keeps listed apart.
  static List<String> pathsIn(String output) => [
    for (final line in output.split('\n').map((line) => line.trim()))
      if (p.isAbsolute(line)) line,
  ];

  /// How many projects `dart pub cache gc --dry-run` printed in [output]
  /// as keeping their packages, each on a bulleted line.
  static int projectsIn(String output) => output
      .split('\n')
      .where((line) => line.startsWith(_projectBullet))
      .length;

  @override
  bool operator ==(Object other) =>
      other is PubCacheGcReport &&
      other.bytes == bytes &&
      other.activeProjects == activeProjects &&
      listEquals(other.paths, paths);

  @override
  int get hashCode => Object.hash(bytes, activeProjects, Object.hashAll(paths));
}
