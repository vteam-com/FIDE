import 'package:fide/models/import_graph.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';

/// Reads the [ImportGraph] of a whole project from the disk: its `lib`,
/// tests and tools, generated code included, as a dependency may go
/// through it.
abstract final class ImportGraphReader {
  /// The graph of every Dart file of the project at [projectPath], read and
  /// parsed at once: for an isolate, never the UI's.
  static ImportGraph readSync(String projectPath) {
    final paths = ProjectPaths(projectPath);
    return ImportGraph.parse({
      for (final file in const ProjectFileWalker().dartFilesSync(projectPath))
        paths.relativeOf(file): ?ProjectConfigReader.readOrNullSync(file),
    }, packageName: ProjectConfigReader.packageNameIn(projectPath));
  }
}
