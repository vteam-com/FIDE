import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/outline_node.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/widget_wrapper.dart';
import 'package:fide/providers/active_editor.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/outline_controller.dart';
import 'package:fide/providers/outline_providers.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/services/widget_editor.dart';
import 'package:fide/widget_services/rename_prompt.dart';
import 'package:fide/widgets/busy_bar.dart';
import 'package:fide/widgets/container_counter.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/more_menu_button.dart';
import 'package:fide/widgets/outline_kind_icon.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The outline of the selected file, nested under its row in a project
/// tree: its declarations, headings or keys, the widget tree of the
/// declaration under the editor's cursor, the entries under the cursor
/// highlighted and the declaration's consumers counted. Each widget-tree
/// entry has a menu of widget edits (wrap, remove, swap, move), on its
/// ⋯ button under the cursor and on a secondary click. Nothing for a file
/// type without an outline, or while its row folds it.
class FileOutline extends ConsumerWidget {
  /// Creates the outline of the file at [path].
  const FileOutline({super.key, required this.path});

  /// The file outlined; its editor text when open, else its saved text.
  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFolded = ref.watch(
      foldedOutlinePathProvider.select((folded) => folded == path),
    );
    if (isFolded || ref.watch(outlineParserProvider(path)) == null) {
      return const SizedBox.shrink();
    }
    final outline = ref.watch(outlineControllerProvider(path));
    // An outline that never parsed says why; a later failure, such as
    // YAML mid-edit, keeps the last one shown
    if (outline.nodes.isEmpty && outline.error.isNotEmpty) {
      return _buildError(ref, outline.error);
    }
    final selectedWidget = outline.selectedWidget;
    // One bar over the outline while it renames, edits or counts; its rows
    // show nothing of that work
    return BusyBar.over(
      busy: outline.isBusy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (:node, :foldedWidgets) in outline.shownNodes)
            _buildNode(
              context,
              ref,
              outline,
              node,
              foldedWidgets,
              isSelectedWidget: node.isSameAs(selectedWidget),
            ),
        ],
      ),
    );
  }

  /// The row telling the file can't be outlined, [error] in its tooltip;
  /// clicking it parses the file again.
  Widget _buildError(WidgetRef ref, String error) {
    return TreeRow(
      icon: StatusIndicator.tone(StatusTone.error),
      name: EditorStrings.parseError,
      note: EditorStrings.parseErrorNote(error),
      onTap: ref.read(outlineControllerProvider(path).notifier).parse,
    );
  }

  /// One entry of [outline] with its icon and label, highlighted when the
  /// cursor is on it; [foldedWidgets] counts the widgets folded under it.
  /// A widget-tree entry opens its widget menu on a secondary click, and
  /// on its ⋯ button when [isSelectedWidget], the innermost under the
  /// cursor.
  Widget _buildNode(
    BuildContext context,
    WidgetRef ref,
    OutlineState outline,
    OutlineNode node,
    int foldedWidgets, {
    required bool isSelectedWidget,
  }) {
    final kind = node.kind;
    // Moving the cursor there also unfolds the entry's widget tree
    void goToNode() => ref
        .read(activeEditorProvider)
        .navigateToLine(node.line, column: node.column);
    return TreeRow(
      icon: OutlineKindIcon(kind),
      name: node.name,
      depth: node.level,
      highlighted: outline.isHighlighted(node),
      onTap: goToNode,
      onContextMenu: kind.isWidget && !outline.isEditing
          ? (position) => _showWidgetMenu(context, ref, node, position)
          : null,
      showMenuButton: isSelectedWidget,
      trailing: [
        if (foldedWidgets > 0)
          ContainerCounter(
            count: foldedWidgets,
            tooltip: EditorStrings.buildsWidgets(
              foldedWidgets.count(AppStrings.widgetNoun),
            ),
          ),
        ?_buildConsumerCount(outline, node),
      ],
      actions: [
        if (outline.isCounted(node) && !outline.isEditing)
          MoreMenuButton(
            onPressed: (position) =>
                _showNodeMenu(context, ref, node, position),
          ),
      ],
    );
  }

  /// [node]'s caller count, which its menu's Show Callers lists in
  /// the Info tab; null while they are found or renamed, the outline's bar telling, or
  /// when [node] isn't the counted entry.
  Widget? _buildConsumerCount(OutlineState outline, OutlineNode node) {
    final consumers = outline.consumersOf(node);
    if (consumers == null || outline.isRenaming) return null;
    return ContainerCounter(
      count: consumers.length,
      tooltip: consumers.length.count(AppStrings.callerNoun),
    );
  }

  /// [node]'s actions: Rename, and Show Callers, listing its callers in
  /// the Info tab.
  void _showNodeMenu(
    BuildContext context,
    WidgetRef ref,
    OutlineNode node,
    Offset position,
  ) {
    showActionMenu(context, position, [
      IconMenuItem(
        value: () => _rename(context, ref, node),
        icon: RenamePrompt.icon,
        label: EditorStrings.renameMenu,
      ),
      IconMenuItem(
        value: () => showRightPanelTab(ref.read, RightPanelTab.info),
        icon: RightPanelTab.info.icon,
        label: EditorStrings.showCallers,
      ),
    ]);
  }

  /// [node]'s widget edits that apply to it: wrap it in a common widget or
  /// one the user names, remove it in favor of its children, swap it with
  /// its parent, move it among the widgets of its list.
  void _showWidgetMenu(
    BuildContext context,
    WidgetRef ref,
    OutlineNode node,
    Offset position,
  ) {
    final editor = ref
        .read(outlineControllerProvider(path).notifier)
        .widgetEditorOf(node);
    if (editor == null) return;
    void edit(WidgetEdit change) => _editWidget(context, ref, node, change);
    final reshapes = [
      if (editor.canRemove)
        IconMenuItem<VoidCallback>(
          value: () => edit((editor) => editor.remove()),
          icon: Icons.layers_clear,
          label: EditorStrings.removeWidget,
        ),
      if (editor.canSwapWithParent)
        IconMenuItem<VoidCallback>(
          value: () => edit((editor) => editor.swapWithParent()),
          icon: Icons.swap_vert,
          label: EditorStrings.swapWithParent,
        ),
      if (editor.canMoveUp)
        IconMenuItem<VoidCallback>(
          value: () => edit((editor) => editor.moveUp()),
          icon: Icons.arrow_upward,
          label: EditorStrings.moveUp,
        ),
      if (editor.canMoveDown)
        IconMenuItem<VoidCallback>(
          value: () => edit((editor) => editor.moveDown()),
          icon: Icons.arrow_downward,
          label: EditorStrings.moveDown,
        ),
    ];
    showActionMenu(context, position, [
      for (final wrapper in WidgetWrapper.common)
        IconMenuItem(
          value: () => edit((editor) => editor.wrap(wrapper)),
          icon: Icons.crop_free,
          label: EditorStrings.wrapWith(wrapper.name),
        ),
      IconMenuItem(
        value: () => _wrapWithNamed(context, ref, node),
        icon: Icons.crop_free,
        label: EditorStrings.wrapWithWidget,
      ),
      if (reshapes.isNotEmpty) ...[const PopupMenuDivider(), ...reshapes],
    ]);
  }

  /// Asks for a widget's name and wraps [node] in it.
  Future<void> _wrapWithNamed(
    BuildContext context,
    WidgetRef ref,
    OutlineNode node,
  ) async {
    final name = await MessageBox.promptForText(
      context,
      title: EditorStrings.wrapNamed(node.name),
      labelText: EditorStrings.widget,
      hintText: EditorStrings.enterWidgetClassName,
      confirmLabel: EditorStrings.wrap,
    );
    if (!context.mounted || name == null || name.trim().isEmpty) return;
    final wrapper = WidgetWrapper.named(name);
    if (wrapper == null) {
      MessageBox.showError(context, EditorStrings.notAWidgetName(name));
      return;
    }
    await _editWidget(context, ref, node, (editor) => editor.wrap(wrapper));
  }

  /// Makes [edit] to [node], then moves the caret to the widget edited, or
  /// says why it couldn't.
  Future<void> _editWidget(
    BuildContext context,
    WidgetRef ref,
    OutlineNode node,
    WidgetEdit edit,
  ) async {
    try {
      final at = await ref
          .read(outlineControllerProvider(path).notifier)
          .editWidget(node, edit);
      if (context.mounted) {
        await openFileAtLine(ref.read, path, at.line, column: at.column);
      }
    } catch (e) {
      if (context.mounted) {
        MessageBox.showError(
          context,
          ReadableError.failed(EditorStrings.editTheWidget, e),
        );
      }
    }
  }

  /// Asks for a new name and renames [node] and its uses across the
  /// project, reporting how many files changed.
  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    OutlineNode node,
  ) async {
    final controller = ref.read(outlineControllerProvider(path).notifier);
    if (!controller.canRename) return;
    await RenamePrompt.show(
      context,
      name: node.usedName,
      rename: (newName) => controller.rename(node, newName),
    );
  }
}
