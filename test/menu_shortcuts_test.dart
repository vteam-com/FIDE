import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/menu_shortcuts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

void main() {
  /// The commands run by their shortcut, in order.
  late List<String> ran;

  /// The keys the focused widget received.
  late List<LogicalKeyboardKey> received;

  setUp(() {
    ran = [];
    received = [];
  });

  /// Pumps the shortcuts of a Find, a disabled Save and a Clear Terminal
  /// over a focused widget taking every key, the terminal active when
  /// [isShellActive].
  Future<void> pumpShortcuts(
    WidgetTester tester, {
    bool isShellActive = false,
  }) async {
    await pumpApp(
      tester,
      MenuShortcuts(
        isShellActive: () => isShellActive,
        menus: [
          PlatformMenu(
            label: 'Edit',
            menus: [
              PlatformMenuItem(
                label: 'Find',
                shortcut: AppShortcut.find,
                onSelected: () => ran.add('Find'),
              ),
              const PlatformMenuItem(label: 'Save', shortcut: AppShortcut.save),
              PlatformMenuItemGroup(
                members: [
                  PlatformMenuItem(
                    label: 'Clear',
                    shortcut: AppShortcut.clearTerminal,
                    onSelected: () => ran.add('Clear'),
                  ),
                ],
              ),
            ],
          ),
        ],
        child: Focus(
          autofocus: true,
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent) received.add(event.logicalKey);
            return KeyEventResult.handled;
          },
          child: const SizedBox(),
        ),
      ),
    );
    await tester.pump();
  }

  /// Presses [key] with [modifiers] held.
  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key,
    List<LogicalKeyboardKey> modifiers,
  ) async {
    for (final modifier in modifiers) {
      await tester.sendKeyDownEvent(modifier);
    }
    await tester.sendKeyEvent(key);
    for (final modifier in modifiers.reversed) {
      await tester.sendKeyUpEvent(modifier);
    }
  }

  const offMacOS = TargetPlatformVariant({
    TargetPlatform.windows,
    TargetPlatform.linux,
  });
  const control = LogicalKeyboardKey.controlLeft;
  const shift = LogicalKeyboardKey.shiftLeft;

  testWidgets('Ctrl runs a menu item before the widget focused', (
    tester,
  ) async {
    await pumpShortcuts(tester);
    await press(tester, LogicalKeyboardKey.keyF, [control]);
    expect(ran, ['Find']);
    expect(received, isNot(contains(LogicalKeyboardKey.keyF)));
  }, variant: offMacOS);

  testWidgets('a disabled item leaves its keys to the widget focused', (
    tester,
  ) async {
    await pumpShortcuts(tester);
    await press(tester, LogicalKeyboardKey.keyS, [control]);
    expect(received, contains(LogicalKeyboardKey.keyS));
  }, variant: offMacOS);

  testWidgets("the terminal keeps its shell's keys, not the others", (
    tester,
  ) async {
    await pumpShortcuts(tester, isShellActive: true);
    await press(tester, LogicalKeyboardKey.keyF, [control]);
    expect(ran, isEmpty);
    expect(received, contains(LogicalKeyboardKey.keyF));

    await press(tester, LogicalKeyboardKey.keyK, [control, shift]);
    expect(ran, ['Clear']);
  }, variant: offMacOS);

  testWidgets('macOS binds the shortcuts itself', (tester) async {
    await pumpShortcuts(tester);
    await press(tester, LogicalKeyboardKey.keyF, [LogicalKeyboardKey.metaLeft]);
    expect(ran, isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
