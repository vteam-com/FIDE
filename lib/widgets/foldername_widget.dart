import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/project_node.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/widgets/container_counter.dart';
import 'package:fide/widgets/file_icon_utils.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:material_ui/material_ui.dart';

/// The row of a folder in a project tree, as a [TreeRow]: its folder glyph,
/// open while [isExpanded], its name, then [trailing] and the count of its
/// entries; filled while open or matching a filter, as a
/// [TreeBranch.toggled] row is, and in the error color when it can't be
/// read.
class FolderNameWidget extends StatelessWidget {
  /// Creates the row of the folder [node].
  const FolderNameWidget({
    super.key,
    required this.node,
    this.isExpanded = false,
    this.isFiltered = false,
    this.hasError = false,
    this.rootPath,
    this.onTap,
    this.onShowContextMenu,
    this.trailing,
  });

  /// Whether the folder couldn't be read, such as when access is denied.
  final bool hasError;

  /// Whether the folder is open, its entries shown under it.
  final bool isExpanded;

  /// Whether the folder matches the tree's filter.
  final bool isFiltered;

  /// The folder shown.
  final ProjectNode node;

  /// Opens the folder's context menu at the given global position.
  final ValueChanged<Offset>? onShowContextMenu;

  /// Called when the row is tapped, such as to open or close the folder.
  final VoidCallback? onTap;

  /// Project root; the tooltip shows the folder's path relative to it.
  final String? rootPath;

  /// Shown after the name, before the child counter, e.g. a warning.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color? nameColor;
    final Color iconColor;
    if (hasError) {
      nameColor = StatusTone.error.readableIn(colorScheme);
      iconColor = StatusTone.error.readableIn(colorScheme);
    } else if (node.isHidden) {
      nameColor = colorScheme.onSurfaceVariant;
      iconColor = colorScheme.onSurfaceVariant;
    } else {
      nameColor = null;
      iconColor = colorScheme.primary;
    }

    return TreeRow(
      icon: hasError
          ? Icon(
              node.isDirectory
                  ? FileIconUtils.inaccessibleFolder
                  : FileIconUtils.iconOf(FileCategory.other),
              color: iconColor,
            )
          : FileIconUtils.folder(isOpen: isExpanded, color: iconColor),
      name: node.name,
      path: node.path,
      rootPath: rootPath,
      nameStyle: nameColor == null
          ? null
          : AppTextStyle.body.copyWith(color: nameColor),
      highlighted: isExpanded || isFiltered,
      showMenuButton: isExpanded,
      onTap: onTap,
      onContextMenu: onShowContextMenu,
      trailing: [
        ?trailing,
        if (node.children.isNotEmpty)
          ContainerCounter(
            count: node.children.length,
            tooltip: EditorStrings.filesInTheFolder,
          ),
        if (hasError)
          node.loadResult == LoadChildrenResult.accessDenied
              ? Icon(
                  Icons.lock,
                  color: StatusTone.error.readableIn(colorScheme),
                )
              : StatusIndicator.tone(StatusTone.error),
      ],
    );
  }
}
