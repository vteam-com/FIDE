import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/editor_caret.dart';
import 'package:fide/providers/active_editor.dart';
import 'package:fide/providers/analyzer_tab_providers.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/widget_services/coverage_actions.dart';
import 'package:fide/widget_services/file_action.dart';
import 'package:fide/widget_services/rename_prompt.dart';
import 'package:fide/widget_services/spelling_card.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What the light bulb at the editor's caret offers for the name there:
/// go to its declaration, rename it across the project, search the
/// project for it, accept its unknown word, and on a line no test runs,
/// write its test or leave it out of the coverage report; [menuItems]
/// adds where to reveal the file.
enum CaretAction {
  /// Shows where the project declares the name, as ⌘-click does.
  goToDefinition(AppStrings.goToDefinition, Icons.arrow_outward),

  /// Renames the name's declaration and every use of it.
  rename(AppStrings.rename2, RenamePrompt.icon),

  /// Searches the project for the name, in the left panel's Search tab.
  searchInFiles(AppStrings.searchInFiles, Icons.search_outlined),

  /// Lists the name's word the Spelling check doesn't know as right, in
  /// the project's cSpell word list, as the Strings tab's Accept Word does.
  acceptWord(AppStrings.acceptWord, Icons.check),

  /// Has the AI write the tests running the lines of the declaration the
  /// caret is in that no test runs, as the Coverage view's Write Test does.
  writeTest(AppStrings.writeTest, AppIcon.ai),

  /// Leaves the declaration the caret is in, whose lines no test runs, out
  /// of the coverage report, as the Coverage view does for entry points.
  ignoreInCoverage(AppStrings.ignoreInCoverage, Icons.visibility_off_outlined);

  const CaretAction(this.label, this.icon);

  /// The action's glyph.
  final IconData icon;

  /// The button's label.
  final String label;

  /// Whether the action applies to [caret]: the declaration actions to a
  /// name of a Dart file, in an open project; the search to any text;
  /// Accept Word to a name holding a word the Spelling check flags there.
  bool appliesTo(EditorCaret caret, WidgetRef ref) =>
      caret.name.isNotEmpty &&
      switch (this) {
        searchInFiles => true,
        acceptWord => _unknownWord(ref, caret) != null,
        writeTest => switch (_gapAt(ref, caret)?.kind) {
          null || CoverageGapKind.unused => false,
          _ => true,
        },
        ignoreInCoverage => _gapAt(ref, caret) != null,
        goToDefinition || rename =>
          FileTypeUtils.isDartFile(caret.filePath) &&
              ref.read(referenceFinderProvider) != null,
      };

  /// The light bulb's menu for [caret]: the actions applying to its name,
  /// then the file's reveals (in the system's file manager, FIDE's
  /// Explorer, Organized and Analyzer tabs), each entry running its action.
  static List<PopupMenuEntry<VoidCallback>> menuItems(
    BuildContext context,
    WidgetRef ref,
    EditorCaret caret,
  ) {
    final path = caret.filePath;
    final shell = ref.read(desktopShellProvider);
    final projectPath = ref.read(currentProjectPathProvider);
    final analyzerFiles = ref.read(analyzerFindingFilesProvider).keys;
    final reveals = [
      for (final action in FileAction.values)
        if ((action.isRevealInFide ||
                action == FileAction.revealInAnalyzer ||
                action == FileAction.revealInFileManager) &&
            action.appliesTo(
              path,
              isDirectory: false,
              projectPath: projectPath,
              analyzerFiles: analyzerFiles,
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
        acceptWord => _accept(ref, caret),
        writeTest || ignoreInCoverage => _coverage(context, ref, caret),
      };

  /// The coverage gap the caret's line is in; null when it is in none.
  static CoverageGap? _gapAt(WidgetRef ref, EditorCaret caret) =>
      CoverageActions.gapAt(
        ref.read(coverageProvider).value,
        caret.filePath,
        caret.line,
      );

  /// Writes the test of the gap the caret's line is in, or leaves it out
  /// of the coverage report, as the action is.
  Future<void> _coverage(
    BuildContext context,
    WidgetRef ref,
    EditorCaret caret,
  ) async {
    final report = ref.read(coverageProvider).value;
    final gap = _gapAt(ref, caret);
    if (report == null || gap == null) return;
    if (this == writeTest) {
      CoverageActions.writeTest(ref, report, gap);
    } else {
      await CoverageActions.ignore(context, ref, report, [gap]);
    }
  }

  /// The first word of [caret]'s name the Spelling check flags on its
  /// line, or null when it flags none there.
  static String? _unknownWord(WidgetRef ref, EditorCaret caret) {
    final name = caret.name.toLowerCase();
    final findings = ref.read(spellingProvider).value?.findings ?? const [];
    for (final finding in findings) {
      if (finding.path == caret.filePath &&
          finding.line == caret.line &&
          name.contains(finding.word)) {
        return finding.word;
      }
    }
    return null;
  }

  /// Accepts the unknown word of [caret]'s name, as the Strings tab does.
  static Future<void> _accept(WidgetRef ref, EditorCaret caret) async {
    final word = _unknownWord(ref, caret);
    final rootPath = ref.read(spellingProvider).value?.rootPath;
    if (word == null || rootPath == null) return;
    SpellingCard.acceptWords(ref, rootPath, [word]);
  }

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
