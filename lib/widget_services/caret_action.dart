import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/editor_caret.dart';
import 'package:fide/providers/active_editor.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/quick_fix_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/widget_services/file_action.dart';
import 'package:fide/widget_services/rename_prompt.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What the light bulb at the editor's caret offers for the name there:
/// go to its declaration, rename it across the project, search the
/// project for it; [menuItems] adds where to reveal the file.
enum CaretAction {
  /// Shows where the project declares the name, as ⌘-click does.
  goToDefinition(AppStrings.goToDefinition, Icons.arrow_outward),

  /// Renames the name's declaration and every use of it.
  rename(AppStrings.rename2, RenamePrompt.icon),

  /// Searches the project for the name, in the left panel's Search tab.
  searchInFiles('Search in Files', Icons.search_outlined);

  const CaretAction(this.label, this.icon);

  /// The action's glyph.
  final IconData icon;

  /// The button's label.
  final String label;

  /// Whether the action applies to [caret]: the declaration actions to a
  /// name of a Dart file, in an open project; the search to any text.
  bool appliesTo(EditorCaret caret, WidgetRef ref) =>
      caret.name.isNotEmpty &&
      switch (this) {
        searchInFiles => true,
        goToDefinition || rename =>
          FileTypeUtils.isDartFile(caret.filePath) &&
              ref.read(referenceFinderProvider) != null,
      };

  /// The light bulb's menu for [caret]: the actions applying to its name,
  /// then the file's reveals (in the system's file manager, FIDE's
  /// Explorer and Organized tabs), each entry running its action.
  static List<PopupMenuEntry<VoidCallback>> menuItems(
    BuildContext context,
    WidgetRef ref,
    EditorCaret caret,
  ) {
    final path = caret.filePath;
    final shell = ref.read(desktopShellProvider);
    final projectPath = ref.read(currentProjectPathProvider);
    final reveals = [
      for (final action in FileAction.values)
        if ((action.isRevealInFide ||
                action == FileAction.revealInFileManager) &&
            action.appliesTo(
              path,
              isDirectory: false,
              projectPath: projectPath,
            ))
          action,
    ];
    final actions = [
      for (final action in values)
        if (action.appliesTo(caret, ref)) action,
    ];
    return [
      for (final action in actions)
        IconMenuItem(
          value: () => action.run(context, ref, caret),
          icon: action.icon,
          label: action.label,
        ),
      if (actions.isNotEmpty && reveals.isNotEmpty) const PopupMenuDivider(),
      for (final action in reveals)
        IconMenuItem(
          value: () => action.run(context, ref, path),
          icon: action.icon,
          label: action.labelIn(shell),
        ),
    ];
  }

  /// Runs the action on [caret].
  Future<void> run(BuildContext context, WidgetRef ref, EditorCaret caret) =>
      switch (this) {
        goToDefinition => ref.read(activeEditorProvider).goToDefinition(),
        rename => _rename(context, ref, caret),
        searchInFiles => _search(ref, caret),
      };

  /// Asks for a new name and renames the declaration of [caret]'s name,
  /// saving the open files first.
  static Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    EditorCaret caret,
  ) async {
    final finder = ref.read(referenceFinderProvider);
    if (finder == null) return;
    await RenamePrompt.show(
      context,
      name: caret.name,
      rename: (newName) => ref
          .read(openDocumentsProvider.notifier)
          .applyEdits(
            () => finder.renameAtCaret(
              filePath: caret.filePath,
              offset: caret.offset,
              newName: newName,
            ),
          ),
    );
  }

  /// Shows the Search tab searching the project for [caret]'s name.
  static Future<void> _search(WidgetRef ref, EditorCaret caret) async {
    ref.read(projectSearchRequestProvider.notifier).state = caret.name;
    showLeftPanelTab(ref.read, LeftPanelTab.search);
  }
}
