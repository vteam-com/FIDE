import 'package:fide/widgets/tree_depth.dart';
import 'package:material_ui/material_ui.dart';

/// Content of a tree that is not a row, such as a review or a card under
/// a branch: indented as the rows at its [TreeDepth].
class TreeIndent extends StatelessWidget {
  /// Indents [child] as the rows beside it.
  const TreeIndent({super.key, required this.child});

  /// The content indented.
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(
      start: TreeDepth.indentOf(TreeDepth.of(context)),
    ),
    child: child,
  );
}
