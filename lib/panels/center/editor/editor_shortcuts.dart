import 'package:code_forge/code_forge.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The code editor's keyboard shortcuts: CodeForge's own, which are
/// Windows' and Linux's, plus the macOS ones it lacks.
///
/// - ⌘← ⌘→ go to the start and end of the line, ⇧ selecting
/// - ⌘↑ ⌘↓ go to the top and bottom of the file, ⇧ selecting
/// - ⌘⌫ ⌘⌦ delete to the start and end of the line
/// - ⌥↑ ⌥↓ move the line up and down, as in VS Code
///
/// CodeForge already moves by word with ⌥← ⌥→ and deletes words with
/// ⌥⌫ ⌥⌦ on macOS.
class EditorShortcuts {
  /// The shortcuts of the editor showing [controller]'s text.
  static CodeForgeKeyboardShortcuts of(CodeForgeController controller) {
    const defaults = CodeForgeKeyboardShortcuts();
    return CodeForgeKeyboardShortcuts(
      duplicate: defaults.duplicate,
      shiftLineUp: _AnyActivator([
        defaults.shiftLineUp,
        const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true),
      ]),
      shiftLineDown: _AnyActivator([
        defaults.shiftLineDown,
        const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true),
      ]),
      // ⌘⌫ selects to the line start, then CodeForge deletes the selection;
      // at the line start the selection stays empty, so it joins the line
      // to the one above, as macOS does
      deletWordBackward: _AnyActivator([
        defaults.deletWordBackward,
        _PreparedActivator(
          const SingleActivator(LogicalKeyboardKey.backspace, meta: true),
          prepare: () => _selectFromCaret(controller, controller.pressHomeKey),
        ),
      ]),
      deletWordForward: _AnyActivator([
        defaults.deletWordForward,
        _PreparedActivator(
          const SingleActivator(LogicalKeyboardKey.delete, meta: true),
          prepare: () => _selectFromCaret(controller, controller.pressEndKey),
        ),
      ]),
      moveCursorToNextWord: defaults.moveCursorToNextWord,
      moveCursorToPreviousWord: defaults.moveCursorToPreviousWord,
      moveSelectionToNextWord: defaults.moveSelectionToNextWord,
      moveSelectionToPreviousWord: defaults.moveSelectionToPreviousWord,
      moveSelectionUpward: defaults.moveSelectionUpward,
      moveSelectionDownward: defaults.moveSelectionDownward,
      moveSelectionForward: defaults.moveSelectionForward,
      moveSelectionBackward: defaults.moveSelectionBackward,
      lspCodeActions: defaults.lspCodeActions,
      lspSignatureHelp: defaults.lspSignatureHelp,
      showCompletions: defaults.showCompletions,
      showFindBar: defaults.showFindBar,
      showFindAndReplaceBar: defaults.showFindAndReplaceBar,
      jumpToDocumentStart: _AnyActivator([
        defaults.jumpToDocumentStart,
        const SingleActivator(LogicalKeyboardKey.arrowUp, meta: true),
      ]),
      jumpToDocumentEnd: _AnyActivator([
        defaults.jumpToDocumentEnd,
        const SingleActivator(LogicalKeyboardKey.arrowDown, meta: true),
      ]),
      jumpToDocumentStartAndSelectText: _AnyActivator([
        defaults.jumpToDocumentStartAndSelectText,
        const SingleActivator(
          LogicalKeyboardKey.arrowUp,
          meta: true,
          shift: true,
        ),
      ]),
      jumpToDocumentEndAndSelectText: _AnyActivator([
        defaults.jumpToDocumentEndAndSelectText,
        const SingleActivator(
          LogicalKeyboardKey.arrowDown,
          meta: true,
          shift: true,
        ),
      ]),
      // CodeForge has no shortcut moving to the line start or end without
      // selecting: ⌘← first puts the caret there, so selecting to the line
      // start then selects nothing, and CodeForge still reveals the caret
      selectToLineStart: _AnyActivator([
        defaults.selectToLineStart,
        const SingleActivator(
          LogicalKeyboardKey.arrowLeft,
          meta: true,
          shift: true,
        ),
        _PreparedActivator(
          const SingleActivator(LogicalKeyboardKey.arrowLeft, meta: true),
          prepare: controller.pressHomeKey,
        ),
      ]),
      selectToLineEnd: _AnyActivator([
        defaults.selectToLineEnd,
        const SingleActivator(
          LogicalKeyboardKey.arrowRight,
          meta: true,
          shift: true,
        ),
        _PreparedActivator(
          const SingleActivator(LogicalKeyboardKey.arrowRight, meta: true),
          prepare: controller.pressEndKey,
        ),
      ]),
      extendMutliCursorDownward: defaults.extendMutliCursorDownward,
      extendMutliCursorUpward: defaults.extendMutliCursorUpward,
    );
  }

  /// Selects from the caret to where [move] takes it with Shift held, unless
  /// text is selected already, which is then what gets deleted; nothing in
  /// a read-only editor, where CodeForge deletes nothing, so the selection
  /// would only grow.
  static void _selectFromCaret(
    CodeForgeController controller,
    void Function({bool isShiftPressed}) move,
  ) {
    if (controller.readOnly) return;
    if (controller.selection.isCollapsed) move(isShiftPressed: true);
  }
}

/// Accepts a key that any of its [activators] accepts.
class _AnyActivator extends ShortcutActivator {
  /// Accepts what any of [activators] accepts.
  const _AnyActivator(this.activators);

  /// The keys accepted, the first accepting one wins.
  final List<ShortcutActivator> activators;

  @override
  Iterable<LogicalKeyboardKey>? get triggers => [
    for (final activator in activators) ...?activator.triggers,
  ];

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      activators.any((activator) => activator.accepts(event, state));

  @override
  String debugDescribeKeys() =>
      activators.map((activator) => activator.debugDescribeKeys()).join(', ');
}

/// Accepts its [activator]'s key, first running [prepare], so the action
/// the key is bound to does something else: CodeForge runs the action of
/// the shortcut accepting a key right after asking.
class _PreparedActivator extends ShortcutActivator {
  /// Accepts [activator]'s key, running [prepare] before its action.
  const _PreparedActivator(this.activator, {required this.prepare});

  /// The key accepted.
  final ShortcutActivator activator;

  /// Run when the key is accepted, before the action bound to it.
  final VoidCallback prepare;

  @override
  Iterable<LogicalKeyboardKey>? get triggers => activator.triggers;

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) {
    if (!activator.accepts(event, state)) return false;
    prepare();
    return true;
  }

  @override
  String debugDescribeKeys() => activator.debugDescribeKeys();
}
