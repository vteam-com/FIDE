import 'package:fide/models/line_column.dart';
import 'package:fide/panels/center/editor/editor_code_view.dart';
import 'package:fide/panels/center/editor/editor_controllers.dart';
import 'package:fide/panels/center/editor/editor_coverage.dart';
import 'package:fide/panels/center/editor/editor_screen_search_bar.dart';
import 'package:fide/panels/center/editor/editor_screen_status_bar.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:re_highlight/re_highlight.dart';

/// The code of an editor's [controllers] between its find bar, open while
/// searching, whose Escape and Enter keys it handles, and its status bar,
/// rebuilt alone as the caret moves; the lines the last full test run
/// never ran are marked in the code.
class EditorCodePane extends ConsumerWidget {
  /// Creates the pane of [controllers]'s code, highlighted as [language].
  const EditorCodePane({
    super.key,
    required this.controllers,
    required this.language,
    required this.isActive,
    required this.onGoToDefinition,
    required this.onFindNext,
    required this.onFindPrevious,
    required this.onReplaceAll,
    required this.onFormat,
    required this.onToggleAllRegions,
  });

  /// The editor's session and its collaborators.
  final EditorControllers controllers;

  /// Whether the editor still shows, for the work done after a frame.
  final bool Function() isActive;

  /// The syntax highlighting language.
  final Mode language;

  /// Selects the next search match, from the find bar or its Enter key.
  final VoidCallback onFindNext;

  /// Selects the previous search match.
  final VoidCallback onFindPrevious;

  /// Formats the file, from the status bar.
  final VoidCallback onFormat;

  /// Goes to the definition of the name at the caret.
  final VoidCallback onGoToDefinition;

  /// Replaces every search match.
  final VoidCallback onReplaceAll;

  /// Folds or unfolds every region, from the status bar.
  final VoidCallback onToggleAllRegions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = controllers.session;
    final search = controllers.search;
    final coverage = ref.watch(
      coverageProvider.select(
        (report) => report.value?.fileAt(p.normalize(session.filePath)),
      ),
    );
    controllers.coverage.showAfterFrame(
      coverage,
      isDirty: session.isDirty,
      colors: Theme.of(context).colorScheme,
      isActive: isActive,
    );
    return KeyboardListener(
      focusNode: controllers.searchKeysFocusNode,
      onKeyEvent: _handleKeyEvent,
      child: Column(
        children: [
          if (search.isOpen)
            EditorScreenSearchBar(
              controller: search,
              onPreviousMatch: onFindPrevious,
              onNextMatch: onFindNext,
              onReplaceAll: onReplaceAll,
            ),
          Expanded(
            child: EditorCodeView(
              controller: controllers.code,
              undoController: session.undo,
              language: language,
              caret: controllers.caret,
              menuRequests: controllers.actionsRequests,
              codeTheme: controllers.codeTheme,
              shortcuts: controllers.shortcuts,
              definitionClick: controllers.definitionClick,
              onGoToDefinition: onGoToDefinition,
            ),
          ),
          ListenableBuilder(
            listenable: session,
            builder: (_, _) {
              final LineColumn(:line, :column) = session.cursor;
              return EditorScreenStatusBar(
                showDiffView: session.showsDiff,
                regionsExpanded: controllers.folding.regionsExpanded,
                currentLineNumber: line,
                currentColumnNumber: column,
                findings: controllers.diagnostics.onLine(line - 1),
                coverage: EditorCoverage.statusOf(coverage),
                currentMatchIndex: search.currentIndex,
                matchCount: search.matchCount,
                canFormat: _canFormat,
                fileLanguage: FileTypeUtils.languageLabel(session.filePath),
                onToggleAllRegions: onToggleAllRegions,
                onFormatFile: onFormat,
              );
            },
          ),
        ],
      ),
    );
  }

  /// Whether the file can be formatted: not while its diff shows.
  bool get _canFormat =>
      !controllers.session.showsDiff && controllers.session.canFormat;

  /// Closes the find bar on Escape and selects the next match on Enter,
  /// while it is open.
  void _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent || !controllers.search.isOpen) return;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      controllers.search.close();
    } else if (event.logicalKey == LogicalKeyboardKey.enter) {
      onFindNext();
    }
  }
}
