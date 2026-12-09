import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/pubspec.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:path/path.dart' as p;

/// Sorts the dependency sections of every `pubspec.yaml` of a project with
/// fCheck's [fcheck.PubspecDependencySorter], as the `sort_pub_dependencies`
/// lint asks; FIDE offers it only when `dart analyze` reports that lint, so
/// the project asked for it.
class PubspecSorter {
  final FileContentReader _files;

  final ProjectFileWalker _walker;

  /// Creates a sorter finding the pubspecs with [walker] and reading and
  /// writing them with [files].
  const PubspecSorter({
    this._files = const FileContentReader(),
    this._walker = const ProjectFileWalker(),
  });

  /// Sorts every `pubspec.yaml` of the project at [projectPath], its
  /// packages' and examples' too, telling [onFileStart] about each one it
  /// rewrites.
  ///
  /// Returns the paths of the files it rewrote; a file fCheck can't sort
  /// without changing what it declares is left as it is.
  Future<List<String>> sortProject(
    String projectPath, {
    void Function(String path)? onFileStart,
  }) async {
    final changed = <String>[];
    await for (final file in _walker.walk(projectPath)) {
      if (p.basename(file.path) != Pubspec.fileName) continue;
      final yaml = await _files.tryRead(file.path);
      if (yaml == null) continue;
      final sorted = fcheck.PubspecDependencySorter.sort(yaml);
      if (sorted == null) continue;
      onFileStart?.call(file.path);
      await _files.write(file.path, sorted);
      changed.add(file.path);
    }
    return changed;
  }
}
