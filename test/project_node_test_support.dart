import 'package:fide/models/project_node.dart';
import 'package:path/path.dart' as p;

/// The node of [tree] (itself included) at [targetPath], or null.
ProjectNode? findNode(ProjectNode tree, String targetPath) {
  if (tree.path == targetPath) return tree;
  for (final child in tree.children) {
    final found = findNode(child, targetPath);
    if (found != null) return found;
  }
  return null;
}

/// A file node at [path], named after its last segment.
ProjectNode fileNode(String path) =>
    ProjectNode(name: p.basename(path), path: path, type: ProjectNodeType.file);

/// A folder node at [path], named after its last segment, holding
/// [children], none read when not given.
ProjectNode folderNode(String path, [List<ProjectNode>? children]) =>
    ProjectNode(
      name: p.basename(path),
      path: path,
      type: ProjectNodeType.directory,
      children: children,
    );
