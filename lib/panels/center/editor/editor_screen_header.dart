import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/git_diff_stats_provider.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_toggle_button.dart';
import 'package:fide/widgets/diff_counter.dart';
import 'package:fide/widgets/dropdown_menu_button.dart';
import 'package:fide/widgets/file_icon_utils.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:fide/widgets/icon_menu_row.dart';
import 'package:fide/widgets/path_text.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// Renders the editor header with document switching and primary editor actions.
class EditorScreenHeader extends ConsumerWidget {
  /// Creates the editor header.
  const EditorScreenHeader({
    super.key,
    required this.filePaths,
    required this.activeIndex,
    required this.currentFile,
    required this.viewKind,
    required this.isDirty,
    required this.showDiffView,
    required this.showMarkdown,
    required this.onDocumentSelected,
    required this.onToggleDiffView,
    this.onShowMarkdown,
    required this.onToggleSearch,
    required this.onSave,
    required this.onClose,
  });
  final int activeIndex;
  final String currentFile;
  final bool isDirty;
  final VoidCallback onClose;
  final ValueChanged<int> onDocumentSelected;
  final VoidCallback onSave;
  final VoidCallback onToggleDiffView;
  final VoidCallback onToggleSearch;

  /// Paths of the open files in tab order.
  final List<String> filePaths;
  final bool showDiffView;

  /// Whether the Markdown file shows rendered rather than as its text.
  final bool showMarkdown;

  /// Shows Markdown files rendered, or as their text; null hides the
  /// toggle, as for files other than Markdown.
  final ValueChanged<bool>? onShowMarkdown;

  /// How the editor shows [currentFile].
  final FileViewKind viewKind;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HeaderBar.toolbar(
      child: Row(
        children: [
          const _HistoryButtons(),
          // One Expanded holds the name and the unsaved note, so the space
          // they leave goes between them and the actions, which stay at the
          // right edge; Flexible so a long name or a narrow editor shortens
          // the name instead of overflowing the actions
          Expanded(
            child: Row(
              children: [
                if (filePaths.isNotEmpty)
                  Flexible(
                    child: _DocumentPicker(
                      filePaths: filePaths,
                      activeIndex: activeIndex,
                      onSelected: onDocumentSelected,
                    ),
                  ),
                if (isDirty) const Flexible(child: _UnsavedNote()),
              ],
            ),
          ),
          ..._actions(ref),
        ],
      ),
    );
  }

  /// The toggles of the views of the file, then Find, Save and Close.
  List<Widget> _actions(WidgetRef ref) => [
    if (viewKind.hasDiffView &&
        (ref.watch(gitDiffStatsProvider(currentFile)).value?.hasChanges ??
            false))
      CompactToggleButton.header(
        key: const Key('keyEditorDiff'),
        icon: Icons.difference,
        tooltip: EditorStrings.showDiffView,
        isOn: showDiffView,
        onChanged: (_) => onToggleDiffView(),
      ),
    if (onShowMarkdown case final onShowMarkdown?)
      CompactToggleButton.header(
        key: const Key('keyEditorMarkdown'),
        icon: Icons.preview,
        tooltip: EditorStrings.viewAsMarkdown,
        isOn: showMarkdown,
        onChanged: onShowMarkdown,
      ),
    CompactIconButton.header(
      key: const Key('keyEditorFind'),
      icon: AppIcon.find,
      // Find searches the text, which neither view shows
      onPressed: showDiffView || showMarkdown ? null : onToggleSearch,
      tooltip: ShortcutHelpEntry.tooltip(AppStrings.find, AppShortcut.find),
    ),
    CompactIconButton.header(
      key: const Key('keyEditorSave'),
      icon: Icons.download,
      onPressed: isDirty ? onSave : null,
      tooltip: ShortcutHelpEntry.tooltip(AppStrings.save, AppShortcut.save),
    ),
    CompactIconButton.header(
      key: const Key('keyEditorClose'),
      icon: AppIcon.close,
      onPressed: onClose,
      tooltip: ShortcutHelpEntry.tooltip(
        AppStrings.closeDocument,
        AppShortcut.closeDocument,
      ),
    ),
  ];
}

/// Go Back and Go Forward through the files shown.
class _HistoryButtons extends ConsumerWidget {
  const _HistoryButtons();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(
      openDocumentsProvider.select((documents) => documents.history),
    );
    final documents = ref.read(openDocumentsProvider.notifier);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CompactIconButton.header(
          key: const Key('keyEditorGoBack'),
          icon: AppIcon.goBack,
          onPressed: history.canGoBack ? documents.goBack : null,
          tooltip: ShortcutHelpEntry.tooltip(
            AppStrings.goBack,
            AppShortcut.goBack,
          ),
        ),
        CompactIconButton.header(
          key: const Key('keyEditorGoForward'),
          icon: AppIcon.goForward,
          onPressed: history.canGoForward ? documents.goForward : null,
          tooltip: ShortcutHelpEntry.tooltip(
            AppStrings.goForward,
            AppShortcut.goForward,
          ),
        ),
      ],
    );
  }
}

/// The file shown, picking another of the open [filePaths], each with its
/// icon, its path and its Git changes.
class _DocumentPicker extends ConsumerWidget {
  const _DocumentPicker({
    required this.filePaths,
    required this.activeIndex,
    required this.onSelected,
  });

  /// The index in [filePaths] of the file shown.
  final int activeIndex;

  /// Paths of the open files in tab order.
  final List<String> filePaths;

  /// Shows the file at the index picked.
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projectPath = ref.watch(currentProjectPathProvider);
    // Watched here, as the menu builds its entries outside of build
    final diffStats = {
      for (final filePath in filePaths)
        filePath: ref.watch(gitDiffStatsProvider(filePath)).value,
    };

    /// The label of [filePath]: its path from the project, fitting its
    /// width.
    Widget pathOf(String filePath) =>
        PathText(filePath, rootPath: projectPath, style: AppTextStyle.body);
    final active = activeIndex < filePaths.length
        ? filePaths[activeIndex]
        : null;
    return DropdownMenuButton<int>(
      key: const Key('keyMruForFiles'),
      initialValue: activeIndex,
      itemBuilder: (_ /*context*/) => [
        for (final (index, filePath) in filePaths.indexed)
          IconMenuItem<int>(
            value: index,
            icon: null,
            leading: FileIconUtils.ofPath(filePath),
            label: p.basename(filePath),
            labelWidget: pathOf(filePath),
            trailing: DiffCounter(gitStats: diffStats[filePath]),
            // A fixed width: menus measure their entries, which a one-line
            // path can't report
            width: AppSize.fileMenuWidth,
          ),
      ],
      onSelected: onSelected,
      label: active == null
          ? const SizedBox.shrink()
          : IconMenuRow(
              icon: null,
              leading: FileIconUtils.ofPath(active),
              label: p.basename(active),
              labelWidget: pathOf(active),
              trailing: DiffCounter(gitStats: diffStats[active]),
            ),
    );
  }
}

/// Tells the file shown has changes not saved.
class _UnsavedNote extends StatelessWidget {
  const _UnsavedNote();

  @override
  Widget build(BuildContext context) => Padding(
    padding: AppPadding.message,
    child: Text(
      EditorStrings.unsavedChanges,
      overflow: TextOverflow.ellipsis,
      maxLines: 1,
      style: StatusTone.warning.toned(context),
    ),
  );
}
