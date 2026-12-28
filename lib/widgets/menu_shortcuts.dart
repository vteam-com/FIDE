import 'package:fide/constants/constants.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Binds the shortcuts of [menus] over [child] where the platform has no
/// native menu bar to (Windows, Linux), as Flutter's own menus only show
/// them; does nothing on macOS, whose menu bar binds them.
///
/// As there, a shortcut runs its item wherever the focus is, before the
/// widget focused sees the key: the code editor would otherwise take
/// some, such as Ctrl+F, for itself.
class MenuShortcuts extends StatefulWidget {
  /// Creates the binding of the shortcuts of [menus].
  const MenuShortcuts({
    super.key,
    required this.menus,
    required this.isShellActive,
    required this.child,
  });

  /// The app under the shortcuts.
  final Widget child;

  /// Whether the terminal takes the keys now, keeping those its shell
  /// reads ([AppShortcut.isShellKey]).
  final bool Function() isShellActive;

  /// The app's menus; an item with no action leaves its keys alone.
  final List<PlatformMenuItem> menus;

  @override
  State<MenuShortcuts> createState() => _MenuShortcutsState();
}

class _MenuShortcutsState extends State<MenuShortcuts> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_onKey);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;

  /// The items of [menus] that run something, those of their submenus and
  /// groups included.
  static Iterable<PlatformMenuItem> _itemsOf(
    Iterable<PlatformMenuItem> menus,
  ) sync* {
    for (final item in menus) {
      switch (item) {
        case PlatformMenu(:final menus):
          yield* _itemsOf(menus);
        case PlatformMenuItemGroup(:final members):
          yield* _itemsOf(members);
        default:
          yield item;
      }
    }
  }

  /// Runs the menu item [event] is the shortcut of, if any.
  KeyEventResult _onKey(KeyEvent event) {
    if (AppShortcut.usesCommandKey) return KeyEventResult.ignored;
    for (final item in _itemsOf(widget.menus)) {
      final onSelected = item.onSelected;
      final shortcut = item.shortcut;
      if (onSelected == null || shortcut is! SingleActivator) continue;
      final keys = AppShortcut.onPlatform(shortcut);
      if (!keys.accepts(event, HardwareKeyboard.instance)) continue;
      if (AppShortcut.isShellKey(keys) && widget.isShellActive()) continue;
      onSelected();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }
}
