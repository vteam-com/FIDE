import 'package:flutter/widgets.dart';

/// Reads the app's menus whole, whatever their submenus and groups, as
/// their shortcuts, the shortcut help and the command palette all do.
abstract final class MenuItems {
  /// Ellipsis ending labels of commands that ask for more input.
  static const String _ellipsis = '…';

  /// The items of [menus] that run something, those of their submenus and
  /// groups included, in menu order.
  static Iterable<PlatformMenuItem> leavesOf(
    Iterable<PlatformMenuItem> menus,
  ) sync* {
    for (final item in menus) {
      switch (item) {
        case PlatformMenu(:final menus):
          yield* leavesOf(menus);
        case PlatformMenuItemGroup(:final members):
          yield* leavesOf(members);
        default:
          yield item;
      }
    }
  }

  /// The name of the command [item] runs: its label, without the ellipsis
  /// telling it asks for more.
  static String nameOf(PlatformMenuItem item) =>
      item.label.replaceAll(_ellipsis, '');
}
