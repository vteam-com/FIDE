import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// One command of the keyboard shortcut help: the menu it is in, its
/// label and the keys that run it.
class ShortcutHelpEntry {
  /// Creates the entry for the [label] command of [menu], run by [keys].
  const ShortcutHelpEntry({
    required this.menu,
    required this.label,
    required this.keys,
  });

  /// Modifier symbols in the order macOS menus show them.
  static const String _control = '⌃';
  static const String _option = '⌥';
  static const String _shift = '⇧';
  static const String _meta = '⌘';

  /// The Escape key, as tooltips name it.
  static const String _escape = AppStrings.esc;

  /// The Return key, as macOS menus show it.
  static const String _return = '↩';

  /// The arrow keys, drawn rather than named.
  static const String _left = '←';
  static const String _right = '→';

  /// Ellipsis ending labels of commands that ask for more input.
  static const String _ellipsis = '…';

  /// The keys that run the command, each as the platform's menus show it
  /// ([format]); the menu's own shortcut first.
  final List<String> keys;

  /// The command, as its menu item reads.
  final String label;

  /// The top-level menu holding the command, such as File.
  final String menu;

  /// The commands of [menus] that have a keyboard shortcut, in menu order.
  /// [aliases] adds a second key to the item whose shortcut is its key.
  static List<ShortcutHelpEntry> fromMenus(
    List<PlatformMenuItem> menus, {
    Map<SingleActivator, SingleActivator> aliases = const {},
  }) {
    final entries = <ShortcutHelpEntry>[];
    void collect(String menu, Iterable<PlatformMenuItem> items) {
      for (final item in items) {
        switch (item) {
          case PlatformMenu(:final menus):
            collect(menu, menus);
          case PlatformMenuItemGroup(:final members):
            collect(menu, members);
          case PlatformMenuItem(:final SingleActivator shortcut):
            entries.add(
              ShortcutHelpEntry(
                menu: menu,
                label: item.label.replaceAll(_ellipsis, ''),
                keys: [
                  format(shortcut),
                  if (aliases[shortcut] case final alias?) format(alias),
                ],
              ),
            );
          default:
        }
      }
    }

    for (final menu in menus) {
      if (menu is PlatformMenu) collect(menu.label, menu.menus);
    }
    return entries;
  }

  /// The tooltip of a button running [label], followed by its [shortcut]
  /// when it has one, such as `Settings (⌘,)`, `Settings (Ctrl+,)` off
  /// macOS.
  static String tooltip(String label, [SingleActivator? shortcut]) {
    return shortcut == null ? label : '$label (${format(shortcut)})';
  }

  /// The Alt key as the platform names it: `⌥` on macOS, else `Alt`.
  static String get alt =>
      AppShortcut.usesCommandKey ? _option : AppStrings.altKey;

  /// The keys running [shortcut] on this platform
  /// ([AppShortcut.onPlatform]) as its menus show them: `⇧⌘O` on macOS,
  /// `Ctrl+Shift+O` elsewhere.
  static String format(SingleActivator shortcut) {
    final keys = AppShortcut.onPlatform(shortcut);
    final isMac = AppShortcut.usesCommandKey;
    final trigger = switch (keys.trigger) {
      LogicalKeyboardKey.escape => _escape,
      LogicalKeyboardKey.enter => isMac ? _return : AppStrings.enterKey,
      LogicalKeyboardKey.arrowLeft => _left,
      LogicalKeyboardKey.arrowRight => _right,
      final key => key.keyLabel.toUpperCase(),
    };
    return isMac
        ? [
            if (keys.control) _control,
            if (keys.alt) _option,
            if (keys.shift) _shift,
            if (keys.meta) _meta,
            trigger,
          ].join()
        : [
            if (keys.control) AppStrings.ctrlKey,
            if (keys.alt) AppStrings.altKey,
            if (keys.shift) AppStrings.shiftKey,
            trigger,
          ].join(AppStrings.keySeparator);
  }
}
