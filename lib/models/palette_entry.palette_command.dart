part of 'palette_entry.dart';

/// A command the palette runs, named as where else it is offered: a menu's
/// item, an action of a side panel.
class PaletteCommand extends PaletteEntry {
  /// Creates the command [label] of [group], running [run].
  const PaletteCommand({
    required this.label,
    required this.group,
    required this.run,
    this.icon,
    this.keys,
  });

  /// Where the command is offered, such as the menu View.
  final String group;

  /// The command's glyph; null for a menu's, which has none.
  final IconData? icon;

  /// The keys running it, as the platform shows them; null without any.
  final String? keys;

  /// The command's name.
  final String label;

  /// Runs the command.
  final VoidCallback run;

  /// The commands [menus] offer now, in their order: each item enabled,
  /// those whose label is in [except] left out.
  static List<PaletteCommand> ofMenus(
    List<PlatformMenu> menus, {
    Set<String> except = const {},
  }) => [
    for (final menu in menus)
      for (final item in MenuItems.leavesOf(menu.menus))
        if (item.onSelected case final run? when !except.contains(item.label))
          PaletteCommand(
            label: MenuItems.nameOf(item),
            group: menu.label,
            keys: switch (item.shortcut) {
              final SingleActivator keys => ShortcutHelpEntry.format(keys),
              _ => null,
            },
            run: run,
          ),
  ];
}
