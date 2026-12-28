import 'package:fide/constants/constants.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/panel_tab.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/providers/side_panel.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widget_services/app_command.dart';
import 'package:fide/widget_services/native_menu_builder.dart';
import 'package:fide/widgets/icon_menu_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test_support.dart';

void main() {
  testWidgets(
    'the File menu opens with the palette, then the app commands, in their '
    'groups',
    (tester) async {
      final (context, ref) = await pumpContext(tester);
      final menus = NativeMenuBuilder(context: context, ref: ref).buildMenus();
      final file = menus.singleWhere((menu) => menu.label == 'File');

      final groups = [
        for (final group in file.menus.whereType<PlatformMenuItemGroup>())
          [for (final item in group.members) item.label],
      ];

      expect(groups.take(AppCommand.groups.length + 1), [
        ['Go to File…', 'Run Command…'],
        for (final group in AppCommand.groups)
          [for (final command in group) command.label],
      ]);
    },
  );

  testWidgets('the project menu reads each command as the File menu does', (
    tester,
  ) async {
    final (context, ref) = await pumpContext(tester);
    for (final command in AppCommand.values) {
      final row = command.popupItem(context, ref).child! as IconMenuRow;
      final item = command.menuItem(context, ref);

      expect(row.label, item.label);
      expect(row.icon, command.icon);
      expect(item.shortcut, command.shortcut);
    }
  });

  testWidgets(
    'no two menu items share a shortcut, on any platform',
    (tester) async {
      final (context, ref) = await pumpContext(tester);
      final menus = NativeMenuBuilder(context: context, ref: ref).buildMenus();

      final keys = [
        for (final entry in ShortcutHelpEntry.fromMenus(
          menus,
          aliases: AppShortcut.aliases,
        ))
          ...entry.keys,
      ];

      expect(keys.toSet(), hasLength(keys.length));
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
    }),
  );

  testWidgets('the View menu shows each tab of the side panels by its keys', (
    tester,
  ) async {
    final (context, ref) = await pumpContext(tester);
    final menus = NativeMenuBuilder(context: context, ref: ref).buildMenus();
    final view = menus.singleWhere((menu) => menu.label == 'View');
    final items = view.menus.whereType<PlatformMenuItemGroup>().expand(
      (group) => group.members,
    );

    for (final PanelTab tab in [
      ...LeftPanelTab.values,
      ...RightPanelTab.values,
    ]) {
      final item = items.singleWhere((item) => item.shortcut == tab.shortcut);
      expect(item.label, tab.label);
    }

    items
        .singleWhere((item) => item.shortcut == AppShortcut.analyzer)
        .onSelected!();
    expect(ref.read(activeRightPanelTabProvider), RightPanelTab.analyzer);
    expect(ref.read(activePanelProvider), SidePanel.right);
  });

  testWidgets('Clear Terminal is enabled only while the terminal is active', (
    tester,
  ) async {
    final (context, ref) = await pumpContext(tester);

    /// The Edit menu's Clear Terminal item, as the menus build now.
    PlatformMenuItem clearTerminal() {
      final menus = NativeMenuBuilder(context: context, ref: ref).buildMenus();
      final edit = menus.singleWhere((menu) => menu.label == 'Edit');
      return edit.menus
          .whereType<PlatformMenuItemGroup>()
          .expand((group) => group.members)
          .singleWhere((item) => item.shortcut == AppShortcut.clearTerminal);
    }

    expect(clearTerminal().onSelected, isNull);

    ref.read(activePanelProvider.notifier).set(SidePanel.bottom);
    expect(clearTerminal().onSelected, isNotNull);

    ref.read(activePanelProvider.notifier).set(SidePanel.left);
    expect(clearTerminal().onSelected, isNull);
  });
}
