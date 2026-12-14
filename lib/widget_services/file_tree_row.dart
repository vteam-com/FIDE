import 'package:fide/models/file_system_item.dart';
import 'package:fide/providers/git_file_status_provider.dart';
import 'package:fide/widget_services/file_outline.dart';
import 'package:fide/widget_services/selected_file_builder.dart';
import 'package:fide/widgets/filename_widget.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A file's row in a project tree (Explorer, Organized) and, while it is
/// the selected file, its outline nested under it. Under a [rootPath], its
/// Git badge shows the file's status in that repository as it is now.
class FileTreeRow extends ConsumerWidget {
  /// Creates the row of [fileItem].
  const FileTreeRow({
    super.key,
    required this.fileItem,
    this.isRevealed = false,
    this.rootPath,
    this.onTap,
    this.onContextMenu,
    this.trailing,
    this.actions = const [],
  });

  /// The file shown.
  final FileSystemItem fileItem;

  /// Whether the file was revealed in the tree, highlighted like the
  /// selected file.
  final bool isRevealed;

  /// Opens the file's context menu at a global position.
  final ValueChanged<Offset>? onContextMenu;

  /// Called when the row is tapped.
  final VoidCallback? onTap;

  /// Project root, for paths shown relative to it.
  final String? rootPath;

  /// Extra indicator shown after the name, before the Git badge.
  final Widget? trailing;

  /// Buttons at the row's end, inside its hover fill.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projectPath = rootPath;
    final item = projectPath == null
        ? fileItem
        : fileItem.withGitStatus(
            ref.watch(
              gitFileStatusProvider((
                projectPath: projectPath,
                path: fileItem.path,
              )),
            ),
          );
    // Selecting a file rebuilds its row and the one it leaves, not the
    // whole tree
    return SelectedFileBuilder(
      path: fileItem.path,
      builder: (_, isSelected) => TreeBranch(
        header: FileNameWidget(
          fileItem: item,
          isSelected: isRevealed || isSelected,
          rootPath: rootPath,
          onTap: onTap,
          onContextMenu: onContextMenu,
          trailing: trailing,
          actions: actions,
        ),
        isExpanded: isSelected,
        children: [FileOutline(path: fileItem.path)],
      ),
    );
  }
}
