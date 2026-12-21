import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/sub_tab_view.dart';
import 'package:material_ui/material_ui.dart';

/// The views the Explorer tab shows, one at a time; each value's `name` is
/// how the choice is saved.
enum FolderView implements SubTabView {
  /// The project's folders and files as they are on disk.
  tree(EditorStrings.folders, Icons.folder_outlined),

  /// The project's files grouped by what they are (views, models,
  /// services, assets...).
  organized(EditorStrings.organized, Icons.category_outlined),

  /// fCheck's folder layers: the folders nested and ranked by their
  /// dependencies, with the imports between their files.
  layers(EditorStrings.layers, Icons.account_tree_outlined);

  const FolderView(this.label, this.icon);

  @override
  final String label;

  @override
  final IconData icon;
}
