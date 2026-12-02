import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/git_diff_stats_provider.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/services/git_service.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_toggle_button.dart';
import 'package:fide/widgets/diff_counter.dart';
import 'package:fide/widgets/dropdown_menu_button.dart';
import 'package:fide/widgets/file_icon_utils.dart';
import 'package:fide/widgets/header_bar.dart';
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
    final projectPath = ref.watch(currentProjectPathProvider);
    // Watched here, as the menu builds its entries outside of build
    final diffStats = {
      for (final filePath in filePaths)
        filePath: ref.watch(gitDiffStatsProvider(filePath)).value,
    };
    final history = ref.watch(
      openDocumentsProvider.select((documents) => documents.history),
    );
    final documents = ref.read(openDocumentsProvider.notifier);
    return HeaderBar.top(
      child: Row(
        children: [
          const SizedBox(width: AppSpacing.medium),
          CompactIconButton.header(
            key: const Key('keyEditorGoBack'),
            icon: Icons.chevron_left,
            onPressed: history.canGoBack ? documents.goBack : null,
            tooltip: ShortcutHelpEntry.tooltip(
              AppStrings.goBack,
              AppShortcut.goBack,
            ),
          ),
          CompactIconButton.header(
            key: const Key('keyEditorGoForward'),
            icon: Icons.chevron_right,
            onPressed: history.canGoForward ? documents.goForward : null,
            tooltip: ShortcutHelpEntry.tooltip(
              AppStrings.goForward,
              AppShortcut.goForward,
            ),
          ),
          // One Expanded holds the name and the unsaved note, so the space
          // they leave goes between them and the actions, which stay at the
          // right edge; Flexible so a long name or a narrow editor shortens
          // the name instead of overflowing the actions
          Expanded(
            child: Row(
              children: [
                if (filePaths.isNotEmpty)
                  Flexible(
                    child: DropdownMenuButton<int>(
                      key: const Key('keyMruForFiles'),
                      initialValue: activeIndex,
                      itemBuilder: (_ /*context*/) {
                        return filePaths.asMap().entries.map((entry) {
                          return PopupMenuItem<int>(
                            value: entry.key,
                            // A fixed width: menus measure their
                            // entries, which a one-line path can't report
                            child: SizedBox(
                              width: AppSize.fileMenuWidth,
                              child: _documentRow(
                                entry.value,
                                projectPath,
                                diffStats,
                              ),
                            ),
                          );
                        }).toList();
                      },
                      onSelected: onDocumentSelected,
                      label: activeIndex < filePaths.length
                          ? _documentRow(
                              filePaths[activeIndex],
                              projectPath,
                              diffStats,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                if (isDirty)
                  Flexible(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: AppSpacing.xLarge,
                        vertical: AppSpacing.medium,
                      ),
                      child: Text(
                        'Unsaved Changes',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: AppTextStyle.caption.copyWith(
                          color: StatusTone.warning.readableIn(
                            Theme.of(context).colorScheme,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (viewKind.hasDiffView &&
              (ref.watch(gitDiffStatsProvider(currentFile)).value?.hasChanges ??
                  false))
            CompactToggleButton.header(
              key: const Key('keyEditorDiff'),
              icon: Icons.difference,
              tooltip: 'Show Diff View',
              isOn: showDiffView,
              onChanged: (_) => onToggleDiffView(),
            ),
          if (onShowMarkdown case final onShowMarkdown?)
            CompactToggleButton.header(
              key: const Key('keyEditorMarkdown'),
              icon: Icons.preview,
              tooltip: 'View as Markdown',
              isOn: showMarkdown,
              onChanged: onShowMarkdown,
            ),
          CompactIconButton.header(
            key: const Key('keyEditorFind'),
            icon: Icons.search,
            // Find searches the text, which neither view shows
            onPressed: showDiffView || showMarkdown ? null : onToggleSearch,
            tooltip: ShortcutHelpEntry.tooltip(
              AppStrings.find,
              AppShortcut.find,
            ),
          ),
          CompactIconButton.header(
            key: const Key('keyEditorSave'),
            icon: Icons.download,
            onPressed: isDirty ? onSave : null,
            tooltip: ShortcutHelpEntry.tooltip(
              AppStrings.save,
              AppShortcut.save,
            ),
          ),
          CompactIconButton.header(
            key: const Key('keyEditorClose'),
            icon: Icons.close,
            onPressed: onClose,
            tooltip: ShortcutHelpEntry.tooltip(
              AppStrings.closeDocument,
              AppShortcut.closeDocument,
            ),
          ),
        ],
      ),
    );
  }

  /// [filePath]'s file icon, path relative to [projectPath] and Git
  /// changes from [diffStats], as the picker and its entries show them.
  Widget _documentRow(
    String filePath,
    String? projectPath,
    Map<String, GitDiffStats?> diffStats,
  ) {
    return IconMenuRow(
      icon: null,
      leading: FileIconUtils.ofPath(filePath),
      label: p.basename(filePath),
      labelWidget: PathText(
        filePath,
        rootPath: projectPath,
        style: AppTextStyle.label,
      ),
      trailing: DiffCounter(gitStats: diffStats[filePath]),
    );
  }
}
