import 'package:fide/models/project_node.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// Where an entry of the project tree dragged over [child] is dropped:
/// into [folder], filling [child] as the selected entry is while the drop
/// would move it, so the user sees where it goes. A drop that would change
/// nothing, or move a folder into itself, does nothing.
class ProjectDropTarget extends StatelessWidget {
  /// Creates the target moving what is dropped on [child] into [folder].
  const ProjectDropTarget({
    super.key,
    required this.folder,
    required this.onMove,
    required this.child,
  });

  /// What the entry is dropped on.
  final Widget child;

  /// The folder what is dropped moves into, absolute.
  final String folder;

  /// Moves the entry dropped into [folder].
  final void Function(ProjectNode moved, String folder) onMove;

  @override
  Widget build(BuildContext context) => DragTarget<ProjectNode>(
    // Every drop is taken, so one this target refuses never reaches the
    // target around it, such as the project folder around the rows
    onAcceptWithDetails: (details) {
      if (canMove(details.data, folder)) onMove(details.data, folder);
    },
    // Only the drop is filled: the rows inside fill themselves on hover
    builder: (context, candidates, _) => ColoredBox(
      color: candidates.nonNulls.any((node) => canMove(node, folder))
          ? AppTheme.selectedFill(context)
          : Colors.transparent,
      child: child,
    ),
  );

  /// Whether [node] may move into [folder]: it isn't there already, and a
  /// folder doesn't go into itself or one of its own folders.
  static bool canMove(ProjectNode node, String folder) =>
      !p.equals(p.dirname(node.path), folder) &&
      !p.equals(node.path, folder) &&
      !p.isWithin(node.path, folder);
}
