import 'package:code_forge/code_forge.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/editor_caret.dart';
import 'package:fide/panels/center/editor/caret_light_bulb.dart';
import 'package:fide/panels/center/editor/completion_row.dart';
import 'package:fide/panels/center/editor/editor_code_theme.dart';
import 'package:fide/panels/center/editor/editor_definition_click.dart';
import 'package:fide/panels/center/editor/editor_gutter_click.dart';
import 'package:fide/panels/center/editor/editor_metrics.dart';
import 'package:fide/panels/center/editor/editor_popup_style.dart';
import 'package:fide/panels/center/editor/editor_ticker_gate.dart';
import 'package:fide/panels/center/editor/no_hover_card.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/sdk_material_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_highlight/re_highlight.dart';

/// The code of [controller] in a [CodeForge] editor styled as the app,
/// highlighted as [language], with the light bulb at its caret
/// ([CaretLightBulb]), no hover card ([NoHoverCard]), its tickers paused
/// while it can't blink ([EditorTickerGate]), and a click with the
/// definition key down ([definitionClick]) going to the definition
/// ([onGoToDefinition]), and a click on a line number ([gutterClick])
/// toggling its breakpoint ([onGutterClick]).
class EditorCodeView extends StatelessWidget {
  /// Creates the view of [controller]'s code.
  const EditorCodeView({
    super.key,
    required this.controller,
    required this.undoController,
    required this.language,
    required this.caret,
    required this.menuRequests,
    required this.codeTheme,
    required this.shortcuts,
    required this.definitionClick,
    required this.onGoToDefinition,
    required this.gutterClick,
    required this.onGutterClick,
  });

  /// What the caret is on, for the light bulb.
  final ValueListenable<EditorCaret?> caret;

  /// The highlight styles, built once per app theme.
  final EditorCodeTheme codeTheme;

  /// The editor's text and selection.
  final CodeForgeController controller;

  /// Tells a click going to a definition from any other press.
  final EditorDefinitionClick definitionClick;

  /// Tells a click on the line numbers from any other press.
  final EditorGutterClick gutterClick;

  /// The syntax highlighting language.
  final Mode language;

  /// Notifies each time the light bulb's menu is asked for from the
  /// keyboard.
  final Listenable menuRequests;

  /// Goes to the definition of the name at the caret.
  final VoidCallback onGoToDefinition;

  /// Called after a click on the line numbers has put the caret on its
  /// line, to toggle its breakpoint.
  final VoidCallback onGutterClick;

  /// The editor's keys.
  final CodeForgeKeyboardShortcuts shortcuts;

  /// The edits to undo and redo, kept by the session, so they outlast
  /// this view.
  final UndoRedoController undoController;
  @override
  Widget build(BuildContext context) {
    // CodeForge reads its popups' styles once, so a new theme makes a new
    // one, styled by the theme a theme change animates to, not by a frame
    // of the animation
    final brightness = Theme.of(context).brightness;
    final popupTheme = AppTheme.of(brightness);
    final gutterWidth = EditorMetrics.gutterWidth(controller.lineCount);
    return EditorTickerGate(
      // Sees each click after CodeForge has put the caret there
      child: Listener(
        onPointerDown: (event) {
          definitionClick.down(event);
          gutterClick.down(event);
        },
        onPointerUp: (event) {
          final goes = definitionClick.up(
            isSelectionCollapsed: controller.selection.isCollapsed,
          );
          if (goes) onGoToDefinition();
          final numbersWidth = EditorMetrics.lineNumbersWidth(
            controller.lineCount,
          );
          if (gutterClick.up(event, numbersWidth: numbersWidth)) {
            onGutterClick();
          }
        },
        // CodeForge is built with the SDK's Material library
        child: SdkMaterialLocalizations(
          child: CaretLightBulb(
            caret: caret,
            menuRequests: menuRequests,
            left: gutterWidth,
            child: NoHoverCard(
              child: CodeForge(
                key: ValueKey(brightness),
                controller: controller,
                undoController: undoController,
                // With a language server CodeForge needs the file, which
                // the session already shows it, if any
                filePath: controller.openedFile ?? '',
                language: language,
                // The light bulb's strip, between gutter and code
                innerPadding: EditorMetrics.codePadding,
                codeForgeStyling: CodeForgeStyling(
                  textStyle: AppTextStyle.editor,
                  gutterStyle: GutterStyle(
                    gutterWidth: gutterWidth,
                    lineNumberStyle: AppTextStyle.lineNumber(context),
                  ),
                  suggestionStyle: EditorPopupStyle.suggestions(popupTheme),
                  hoverDetailsStyle: EditorPopupStyle.hover(popupTheme),
                ),
                editorTheme: codeTheme.of(Theme.of(context)),
                keyboardShotcuts: shortcuts,
                lspSuggestionBuilder: (_, completion, isSelected) =>
                    CompletionRow(
                      completion: completion,
                      isSelected: isSelected,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
