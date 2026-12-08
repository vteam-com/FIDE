import 'package:fide/models/project_node.dart';

/// The node of [tree] (itself included) at [targetPath], or null.
ProjectNode? findNode(ProjectNode tree, String targetPath) {
  if (tree.path == targetPath) return tree;
  for (final child in tree.children) {
    final found = findNode(child, targetPath);
    if (found != null) return found;
  }
  return null;
}
