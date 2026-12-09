import 'package:fide/models/project_node.dart';
import 'package:fide/models/project_paths.dart';
import 'package:path/path.dart' as p;

/// The files of a project the user works on, leaving out tool output and
/// hidden folders and files; `ProjectFileWalker` finds them on disk.
class ProjectFiles {
  /// The extension of Dart files, as `ProjectFileWalker` takes it.
  static const String dartExtension = '.dart';

  /// Folders left out besides hidden ones: tool output, installed
  /// dependencies and Git data.
  static const Set<String> skippedFolders = {
    ProjectPaths.buildFolder,
    '.dart_tool',
    '.git',
    'node_modules',
    'Pods',
  };

  /// Whether a folder or file named [name] is left out.
  static bool isSkipped(String name) =>
      skippedFolders.contains(name) || ProjectNode.isHiddenName(name);

  /// Paths of the files in the loaded tree under [root], in tree order.
  static List<String> under(ProjectNode root) => [
    for (final file in root.files(skip: (node) => isSkipped(node.name)))
      file.path,
  ];

  /// Whether the file at [path] is listed when looking for [extension]:
  /// it has that extension, when one is given, and isn't left out.
  static bool isListed(String path, String? extension) =>
      !isSkipped(p.basename(path)) &&
      (extension == null || p.extension(path) == extension);
}
