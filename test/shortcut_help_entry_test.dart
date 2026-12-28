import 'package:fide/constants/constants.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Runs [body] as on [platform].
  void on(TargetPlatform platform, void Function() body) {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    body();
  }

  test('names the keys as Windows and Linux do off macOS', () {
    on(TargetPlatform.windows, () {
      expect(ShortcutHelpEntry.format(AppShortcut.openFile), 'Ctrl+Shift+O');
      expect(ShortcutHelpEntry.format(AppShortcut.formatFile), 'Alt+Shift+F');
      expect(ShortcutHelpEntry.format(AppShortcut.submit), 'Enter');
      // Ctrl in place of ⌘ would be Go to Line's, Zoom Out's
      expect(ShortcutHelpEntry.format(AppShortcut.findNext), 'F3');
      expect(ShortcutHelpEntry.format(AppShortcut.goBack), 'Alt+←');
      expect(ShortcutHelpEntry.alt, 'Alt');
    });
  });

  test(
    'formats modifiers in macOS menu order',
    () => on(TargetPlatform.macOS, () {
      expect(
        ShortcutHelpEntry.format(
          const SingleActivator(
            LogicalKeyboardKey.keyG,
            meta: true,
            shift: true,
            control: true,
            alt: true,
          ),
        ),
        '⌃⌥⇧⌘G',
      );
      expect(ShortcutHelpEntry.format(AppShortcut.openFile), '⇧⌘O');
    }),
  );

  test(
    'lists menu items with shortcuts, groups included, with aliases',
    () => on(TargetPlatform.macOS, () {
      final entries = ShortcutHelpEntry.fromMenus([
        PlatformMenu(
          label: 'File',
          menus: [
            PlatformMenuItemGroup(
              members: [
                const PlatformMenuItem(
                  label: 'Go to File…',
                  shortcut: AppShortcut.quickOpen,
                ),
                const PlatformMenuItem(label: 'Open folder'),
              ],
            ),
          ],
        ),
        const PlatformMenu(
          label: 'View',
          menus: [
            PlatformMenuItem(
              label: 'Panel Left',
              shortcut: SingleActivator(LogicalKeyboardKey.digit1, meta: true),
            ),
          ],
        ),
      ], aliases: AppShortcut.aliases);

      expect(
        [for (final e in entries) '${e.menu}|${e.label}|${e.keys.join(' ')}'],
        ['File|Go to File|⌘P ⌘O', 'View|Panel Left|⌘1'],
      );
    }),
  );
}
