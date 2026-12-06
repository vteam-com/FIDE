import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/project_files.dart';
import 'package:fide/models/pubspec.dart';
import 'package:path/path.dart' as p;

/// Sorts the dependency sections of every `pubspec.yaml` of a project with
/// fCheck's [fcheck.PubspecDependencySorter], as the `sort_pub_dependencies`
/// lint asks; FIDE offers it only when `dart analyze` reports that lint, so
/// the project asked for it.
abstract final class PubspecSorter {
  /// Sorts every `pubspec.yaml` of the project at [projectPath], its
  /// packages' and examples' too, telling [onFileStart] about each one it
  /// rewrites.
  ///
  /// Returns the paths of the files it rewrote; a file fCheck can't sort
  /// without changing what it declares is left as it is.
  static Future<List<String>> sortProject(
    String projectPath, {
    void Function(String path)? onFileStart,
  }) async {
    final changed = <String>[];
    await for (final file in ProjectFiles.walk(projectPath)) {
      if (p.basename(file.path) != Pubspec.fileName) continue;
      final sorted = fcheck.PubspecDependencySorter.sort(
        await file.readAsString(),
      );
      if (sorted == null) continue;
      onFileStart?.call(file.path);
      await file.writeAsString(sorted);
      changed.add(file.path);
    }
    return changed;
  }
}
