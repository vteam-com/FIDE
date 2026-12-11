import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// How deep in a tree the rows under it sit: `TreeBranch` sets it one
/// level deeper for its children, `TreeListView` for each of its rows, and
/// every `TreeRow` reads it, indenting its content inside its fill, so a
/// nested row fills the whole width, as a top one does.
class TreeDepth extends InheritedWidget {
  /// Puts the rows of [child] at [depth].
  const TreeDepth({super.key, required this.depth, required super.child});

  /// The level of the rows under this widget, 0 at the top.
  final int depth;

  /// The depth of the rows at [context]: 0 outside any tree.
  static int of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TreeDepth>()?.depth ?? 0;

  /// How far a row [depth] levels deep is indented.
  static double indentOf(int depth) => AppSpacing.xLarge * depth;

  @override
  bool updateShouldNotify(TreeDepth oldWidget) => depth != oldWidget.depth;
}
