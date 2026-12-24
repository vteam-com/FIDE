import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/editor_caret.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/providers/active_editor.dart';
import 'package:fide/providers/ai_prompt_quote.dart';
import 'package:fide/providers/analyzer_tab_providers.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/project_editor.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/services/code_declarations.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/services/prompt_quotes.dart';
import 'package:fide/widget_services/coverage_actions.dart';
import 'package:fide/widget_services/file_action.dart';
import 'package:fide/widget_services/issue_fixes.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widget_services/rename_prompt.dart';
import 'package:fide/widget_services/spelling_card.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// What the light bulb at the editor's caret offers for the name there:
/// go to its declaration, rename it across the project, search the
/// project for it, accept its unknown word, and on a line no test runs,
/// close its coverage gap as the Coverage view does, and ask the AI about
/// the code selected or the declaration the caret is in; [menuItems]
/// leads with the fixes of the quality issues found on the caret's line
/// and adds where to reveal the file.
enum CaretAction {
  /// Shows where the project declares the name, as ⌘-click does.
  goToDefinition(AppStrings.goToDefinition, Icons.arrow_outward),

  /// Renames the name's declaration and every use of it.
  rename(EditorStrings.renameMenu, RenamePrompt.icon),

  /// Searches the project for the name, in the left panel's Search tab.
  searchInFiles(EditorStrings.searchInFiles, AppIcon.searchInFiles),

  /// Lists the name's word the Spelling check doesn't know as right, in
  /// the project's cSpell word list, as the Strings tab's Accept Word does.
  acceptWord(AppStrings.acceptWord, AppIcon.accept),

  /// Closes the coverage gap of the declaration the caret is in, whose
  /// lines no test runs, as the Coverage view does for its kind: Write
  /// Test, Ignore in Coverage, Write Widget Tests or Remove Dead Code,
  /// labeled so ([CoverageGapKind.actionLabel]).
  closeCoverageGap(AppStrings.writeTest, AppIcon.ai),

  /// Quotes the code selected, else the declaration the caret is in, in
  /// the AI panel's prompt, for the user to ask about it or to change it.
  askAi(AppStrings.askAi, AppIcon.ai);

  const CaretAction(this.label, this.icon);

  /// The action's glyph.
  final IconData icon;

  /// The button's label.
  final String label;

  /// Whether the action applies to [caret]: the declaration actions to a
  /// name of a Dart file, in an open project; the search to any text;
  /// Accept Word to a name holding a word the Spelling check flags there;
  /// Ask AI to any place of a file of the open project.
  bool appliesTo(EditorCaret caret, WidgetRef ref) {
    final onName = caret.name.isNotEmpty;
    return switch (this) {
      // Cheap, as the light bulb asks on each caret move: the quote, which
      // may parse the file, is made once pressed
      askAi => _relativePath(ref, caret) != null,
      searchInFiles => onName,
      acceptWord => onName && _unknownWord(ref, caret) != null,
      closeCoverageGap => onName && _gapAt(ref, caret) != null,
      goToDefinition || rename =>
        onName &&
            FileTypeUtils.isDartFile(caret.filePath) &&
            ref.read(referenceFinderProvider) != null,
    };
  }

  /// The quality issues found on [caret]'s line, each holding only its
  /// findings there, which tone the light bulb and lead its menu.
  static List<QualityIssue> issuesAt(WidgetRef ref, EditorCaret caret) =>
      ref.read(qualityIssueIndexProvider).issuesAt(caret.filePath, caret.line);

  /// The light bulb's menu for [caret]: the fixes of the issues on its
  /// line ([IssueFix.of]), each issue's How to Fix, then the actions
  /// applying to its name, then the file's reveals (in the system's file
  /// manager, FIDE's Explorer, Organized and Analyzer tabs), each entry
  /// running its action.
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
    // Named after the kind of the gap it closes, looked up once
    final gapKind = actions.contains(closeCoverageGap)
        ? _gapAt(ref, caret)?.kind
        : null;
    final issues = issuesAt(ref, caret);
    return [
      for (final issue in issues) ...[
        for (final fix in IssueFix.of(issue))
          IconMenuItem(
            value: () => fix.run(context, ref),
            icon: fix.icon,
            label: fix.label,
          ),
        IconMenuItem(
          value: () => IssueRow.showDetails(context, issue),
          icon: AppIcon.lightBulb,
          label: AppStrings.howToFix,
        ),
      ],
      if (issues.isNotEmpty && actions.isNotEmpty) const PopupMenuDivider(),
      for (final action in actions)
        IconMenuItem(
          value: () => action.run(context, ref, caret),
          icon: action._iconFor(gapKind),
          label: action._labelFor(gapKind),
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
        acceptWord => _accept(context, ref, caret),
        closeCoverageGap => _coverage(context, ref, caret),
        askAi => _askAi(ref, caret),
      };

  /// The quote of the code [askAi] asks about at [caret]
  /// ([PromptQuotes.of]): the lines selected, else the declaration of a
  /// Dart file holding the caret's line, the innermost, else that line;
  /// null for a file outside the open project.
  static String? _quoteOf(WidgetRef ref, EditorCaret caret) {
    final path = caret.filePath;
    final relative = _relativePath(ref, caret);
    if (relative == null) return null;
    if (caret.selectsLines) {
      return PromptQuotes.of(relative, caret.firstLine, caret.lastLine);
    }
    final document = ref.read(activeDocumentProvider);
    final holder =
        document == null ||
            document.filePath != path ||
            !FileTypeUtils.isDartFile(path)
        ? null
        : CodeDeclarations.innermostAt(
            CodeDeclarations.of(document.content),
            caret.line,
          );
    return PromptQuotes.of(
      relative,
      holder?.line ?? caret.line,
      holder?.endLine ?? caret.line,
    );
  }

  /// The path of [caret]'s file relative to the open project; null for a
  /// file outside it.
  static String? _relativePath(WidgetRef ref, EditorCaret caret) {
    final projectPath = ref.read(currentProjectPathProvider);
    final path = caret.filePath;
    if (projectPath == null || !p.isWithin(projectPath, path)) return null;
    return ProjectPaths(projectPath).relativeOf(path);
  }

  /// Shows the AI panel, its prompt quoting the code at [caret].
  static Future<void> _askAi(WidgetRef ref, EditorCaret caret) async {
    final quote = _quoteOf(ref, caret);
    if (quote == null) return;
    ref.read(aiPromptQuoteProvider.notifier).quote(quote);
    showRightPanelTab(ref.read, RightPanelTab.ai);
  }

  /// The action's glyph, [closeCoverageGap]'s that of what closes a gap
  /// of [gapKind].
  IconData _iconFor(CoverageGapKind? gapKind) =>
      (this == closeCoverageGap ? gapKind?.actionIcon : null) ?? icon;

  /// The action's label, [closeCoverageGap]'s naming what closes a gap of
  /// [gapKind].
  String _labelFor(CoverageGapKind? gapKind) =>
      (this == closeCoverageGap ? gapKind?.actionLabel : null) ?? label;

  /// The coverage gap the caret's line is in; null when it is in none.
  static CoverageGap? _gapAt(WidgetRef ref, EditorCaret caret) =>
      CoverageActions.gapAt(
        ref.read(coverageProvider).value,
        caret.filePath,
        caret.line,
      );

  /// Closes the gap the caret's line is in, as its kind says.
  static Future<void> _coverage(
    BuildContext context,
    WidgetRef ref,
    EditorCaret caret,
  ) async {
    final report = ref.read(coverageProvider).value;
    final gap = _gapAt(ref, caret);
    if (report == null || gap == null) return;
    await CoverageActions.close(context, ref, report, gap.kind, [gap]);
  }

  /// The first word of [caret]'s name the Spelling check flags on its
  /// line, or null when it flags none there or hasn't run: the light bulb
  /// never starts the project-wide check, reading it only once something
  /// else, such as the Strings tab or the overview, did.
  static String? _unknownWord(WidgetRef ref, EditorCaret caret) {
    if (!ref.read(spellingProvider.exists)) return null;
    final name = caret.name.toLowerCase();
    final findings = ref.read(spellingProvider).value?.findings ?? const [];
    for (final finding in findings) {
      if (finding.location.path == caret.filePath &&
          finding.location.line == caret.line &&
          name.contains(finding.word)) {
        return finding.word;
      }
    }
    return null;
  }

  /// Accepts the unknown word of [caret]'s name, as the Strings tab does.
  static Future<void> _accept(
    BuildContext context,
    WidgetRef ref,
    EditorCaret caret,
  ) async {
    final word = _unknownWord(ref, caret);
    final rootPath = ref.read(spellingProvider).value?.rootPath;
    if (word == null || rootPath == null) return;
    await SpellingCard.acceptWord(context, ref, rootPath, word);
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
          .read(projectEditorProvider)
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
    ref.read(projectSearchRequestProvider.notifier).set(caret.name);
    showLeftPanelTab(ref.read, LeftPanelTab.search);
  }
}
