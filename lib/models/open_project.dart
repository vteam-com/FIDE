import 'package:fide/models/project_node.dart';

/// The project open in the window: its folder and its file tree, written
/// at once, so no reader ever sees one project's path with another's tree;
/// everything else about the project is derived from it.
class OpenProject {
  /// Root folder of the project.
  final String path;

  /// File tree of the project, rooted at [path].
  final ProjectNode root;

  /// Creates the open project at [path] whose tree is [root].
  const OpenProject({required this.path, required this.root});
}
