import 'package:code_forge/code_forge.dart';
import 'package:fide/models/editor_caret.dart';
import 'package:fide/panels/center/editor/editor_breakpoints.dart';
import 'package:fide/panels/center/editor/editor_code_theme.dart';
import 'package:fide/panels/center/editor/editor_coverage.dart';
import 'package:fide/panels/center/editor/editor_definition_click.dart';
import 'package:fide/panels/center/editor/editor_diagnostics.dart';
import 'package:fide/panels/center/editor/editor_folding.dart';
import 'package:fide/panels/center/editor/editor_gutter_click.dart';
import 'package:fide/panels/center/editor/editor_navigator.dart';
import 'package:fide/panels/center/editor/editor_search_controller.dart';
import 'package:fide/panels/center/editor/editor_session.dart';
import 'package:fide/panels/center/editor/editor_shortcuts.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/dart_language_server.dart';
import 'package:fide/services/git_diffs.dart';
import 'package:material_ui/material_ui.dart';

/// The collaborators of one code editor, all working on its [session]'s
/// text, created and disposed together: what the code underlines, marks
/// and folds, the find bar, the moves of the caret, the keys, and what
/// the light bulb at the caret shows, and the debugger's marks.
class EditorControllers {
  /// Creates the collaborators of an editor whose session publishes to
  /// [documents], formats with [formatter], diffs with [git] and shows its
  /// Dart files to [languageServer] when there is one; their work after a
  /// frame runs only while [isActive] says the editor still shows.
  EditorControllers({
    required OpenDocumentsNotifier documents,
    required CodeFormatter formatter,
    required GitDiffs git,
    required DartLanguageServer? languageServer,
    required bool Function() isActive,
  }) : session = EditorSession(
         documents: documents,
         formatter: formatter,
         git: git,
         languageServer: languageServer,
       ) {
    diagnostics = EditorDiagnostics(code, server: languageServer?.diagnostics);
    coverage = EditorCoverage(code);
    breakpoints = EditorBreakpoints(code);
    folding = EditorFolding(code);
    navigator = EditorNavigator(code, isActive);
    search = EditorSearchController(
      code,
      isEditable: () => !session.isUnreadable,
      onMatchSelected: navigator.revealSelectionAfterFrame,
    );
    shortcuts = EditorShortcuts.of(code);
  }

  /// Counts the requests to open the light bulb's menu from the keyboard.
  final ValueNotifier<int> actionsRequests = ValueNotifier(0);

  /// What the caret is on, for the light bulb beside it; null while no
  /// code shows.
  final ValueNotifier<EditorCaret?> caret = ValueNotifier(null);

  /// The debugger's marks: the breakpoints and the line paused at.
  late final EditorBreakpoints breakpoints;

  /// Tells a click on the line numbers, toggling a breakpoint.
  final EditorGutterClick gutterClick = EditorGutterClick();

  /// The highlight styles, built once per app theme.
  final EditorCodeTheme codeTheme = EditorCodeTheme();

  /// The marks of the lines the last full test run never ran.
  late final EditorCoverage coverage;

  /// Tells a click going to a definition from any other press.
  final EditorDefinitionClick definitionClick = EditorDefinitionClick();

  /// The problems the editor underlines: the language server's and the
  /// project's quality findings.
  late final EditorDiagnostics diagnostics;

  /// Folds and unfolds the code's regions.
  late final EditorFolding folding;

  /// Goes to lines and definitions, reveals the selection and focuses the
  /// code.
  late final EditorNavigator navigator;

  /// Find and replace in the editor's text.
  late final EditorSearchController search;

  /// Receives the find bar's Escape and Enter keys.
  final FocusNode searchKeysFocusNode = FocusNode();

  /// The document's text, dirty state, saves, formatting and diff.
  final EditorSession session;

  /// The editor's keys, macOS' among them.
  late final CodeForgeKeyboardShortcuts shortcuts;

  /// The editor's text and selection.
  CodeForgeController get code => session.code;

  /// Disposes every collaborator, the session last, which saves the
  /// unsaved edits.
  void dispose() {
    search.dispose();
    searchKeysFocusNode.dispose();
    diagnostics.dispose();
    caret.dispose();
    actionsRequests.dispose();
    session.dispose();
  }
}
