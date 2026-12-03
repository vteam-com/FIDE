import 'package:material_ui/material_ui.dart';

/// The views the Folder tab shows, one at a time; each value's `name` is
/// how the choice is saved.
enum FolderView {
  /// The project's folders and files as they are on disk.
  tree('Folders', Icons.folder_outlined),

  /// fCheck's folder layers: the folders nested and ranked by their
  /// dependencies, with the imports between their files.
  layers('Layers', Icons.account_tree_outlined);

  const FolderView(this.label, this.icon);

  /// The view's name, as its sub tab's label.
  final String label;

  /// The view's sub tab's icon.
  final IconData icon;
}
