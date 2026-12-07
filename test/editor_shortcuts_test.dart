import 'package:code_forge/code_forge.dart';
import 'package:fide/panels/center/editor/editor_shortcuts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const firstLine = 'first line';
  const middleLine = '  middle line';
  const lastLine = 'last line';
  const text = '$firstLine\n$middleLine\n$lastLine';
  const middleStart = firstLine.length + 1;
  const middleEnd = middleStart + middleLine.length;
  const caretColumn = 6;
  const caret = middleStart + caretColumn;

  /// An editor showing [text], focused, its caret at [caret]; read-only
  /// when [readOnly].
  Future<CodeForgeController> pumpEditor(
    WidgetTester tester, {
    bool readOnly = false,
  }) async {
    final controller = CodeForgeController()
      ..text = text
      ..readOnly = readOnly;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          // CodeForge's caret blinks for ever, as in the editor
          body: TickerMode(
            enabled: false,
            child: CodeForge(
              controller: controller,
              keyboardShotcuts: EditorShortcuts.of(controller),
              codeForgeFeatures: CodeForgeFeatures(autoFocus: true),
            ),
          ),
        ),
      ),
    );
    // CodeForge loads its font, which asks for a relayout once loaded
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    controller.selection = const TextSelection.collapsed(offset: caret);
    await tester.pump();
    return controller;
  }

  /// Presses [key] with ⌘, and ⇧ when [shift].
  Future<void> pressWithMeta(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool shift = false,
  }) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
  }

  testWidgets('⌘← and ⌘→ go to the start and end of the line', (tester) async {
    final controller = await pumpEditor(tester);
    await pressWithMeta(tester, LogicalKeyboardKey.arrowLeft);
    expect(
      controller.selection,
      const TextSelection.collapsed(offset: middleStart),
    );
    await pressWithMeta(tester, LogicalKeyboardKey.arrowRight);
    expect(
      controller.selection,
      const TextSelection.collapsed(offset: middleEnd),
    );
  });

  testWidgets('⇧⌘← and ⇧⌘→ select to the start and end of the line', (
    tester,
  ) async {
    final controller = await pumpEditor(tester);
    await pressWithMeta(tester, LogicalKeyboardKey.arrowLeft, shift: true);
    expect(
      controller.selection,
      const TextSelection(baseOffset: caret, extentOffset: middleStart),
    );
    controller.selection = const TextSelection.collapsed(offset: caret);
    await pressWithMeta(tester, LogicalKeyboardKey.arrowRight, shift: true);
    expect(
      controller.selection,
      const TextSelection(baseOffset: caret, extentOffset: middleEnd),
    );
  });

  testWidgets('⌘↑ and ⌘↓ go to the top and bottom of the file', (tester) async {
    final controller = await pumpEditor(tester);
    await pressWithMeta(tester, LogicalKeyboardKey.arrowUp);
    expect(controller.selection, const TextSelection.collapsed(offset: 0));
    await pressWithMeta(tester, LogicalKeyboardKey.arrowDown);
    expect(
      controller.selection,
      const TextSelection.collapsed(offset: text.length),
    );
  });

  testWidgets('⇧⌘↑ selects to the top of the file', (tester) async {
    final controller = await pumpEditor(tester);
    await pressWithMeta(tester, LogicalKeyboardKey.arrowUp, shift: true);
    expect(
      controller.selection,
      const TextSelection(baseOffset: caret, extentOffset: 0),
    );
  });

  testWidgets('⌘⌫ deletes to the start of the line', (tester) async {
    final controller = await pumpEditor(tester);
    await pressWithMeta(tester, LogicalKeyboardKey.backspace);
    expect(
      controller.text,
      '$firstLine\n${middleLine.substring(caretColumn)}\n$lastLine',
    );
  });

  testWidgets('⌘⌦ deletes to the end of the line', (tester) async {
    final controller = await pumpEditor(tester);
    await pressWithMeta(tester, LogicalKeyboardKey.delete);
    expect(
      controller.text,
      '$firstLine\n${middleLine.substring(0, caretColumn)}\n$lastLine',
    );
  });

  testWidgets('⌘⌫ and ⌘⌦ leave a read-only editor as it is', (tester) async {
    final controller = await pumpEditor(tester, readOnly: true);
    for (final key in [
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.delete,
    ]) {
      await pressWithMeta(tester, key);
      expect(controller.text, text);
      expect(
        controller.selection,
        const TextSelection.collapsed(offset: caret),
      );
    }
  });

  testWidgets('⌥↑ moves the line up', (tester) async {
    final controller = await pumpEditor(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    expect(controller.text, '$middleLine\n$firstLine\n$lastLine');
  });
}
