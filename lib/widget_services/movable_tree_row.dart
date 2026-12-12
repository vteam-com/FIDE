import 'package:fide/constants/constants.dart';
import 'package:fide/models/project_node.dart';
import 'package:fide/widget_services/project_drop_target.dart';
import 'package:fide/widgets/file_icon_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// A row of the Explorer that moves what it shows when dragged onto a
/// folder, and takes what is dropped on it: into its folder, or into the
/// folder holding its file ([ProjectDropTarget]).
class MovableTreeRow extends StatelessWidget {
  /// Creates the row of [node], built as [child].
  const MovableTreeRow({
    super.key,
    required this.node,
    required this.onMove,
    required this.child,
  });

  /// The row.
  final Widget child;

  /// The file or folder the row shows.
  final ProjectNode node;

  /// Moves the entry dropped on the row into a folder.
  final void Function(ProjectNode moved, String folder) onMove;

  @override
  Widget build(BuildContext context) => ProjectDropTarget(
    folder: node.isDirectory ? node.path : p.dirname(node.path),
    onMove: onMove,
    child: Draggable<ProjectNode>(
      data: node,
      maxSimultaneousDrags: 1,
      feedback: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.medium),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.medium,
            children: [
              if (node.isDirectory)
                const Icon(Icons.folder)
              else
                FileIconUtils.ofPath(node.path),
              Text(node.name, style: AppTextStyle.body),
            ],
          ),
        ),
      ),
      child: child,
    ),
  );
}
