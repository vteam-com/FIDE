import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:fide/providers/panel_tab.dart';
import 'package:material_ui/material_ui.dart';

/// The left panel's tabs, in display order; each value's `index` is its
/// position in the tab bar: finding code (Explorer, Search), then the
/// project's changes and dependencies (Git, Packages), then executing it
/// (Test, then Run & Debug at the end, nearest the editor).
enum LeftPanelTab implements PanelTab {
  folder(
    Key('keyTabFolder'),
    AppStrings.explorer,
    Icons.folder_outlined,
    shortcut: AppShortcut.explorer,
  ),
  search(
    Key('keyTabSearch'),
    AppStrings.search,
    AppIcon.searchInFiles,
    shortcut: AppShortcut.search,
  ),
  git(
    Key('keyTabGit'),
    AppStrings.git,
    Icons.commit_outlined,
    shortcut: AppShortcut.git,
  ),
  packages(
    Key('keyTabPackages'),
    AppStrings.packages,
    Icons.inventory_2_outlined,
    shortcut: AppShortcut.packages,
  ),
  test(
    Key('keyTabTest'),
    AppStrings.test,
    Icons.check_circle_outlined,
    shortcut: AppShortcut.test,
  ),
  run(
    Key('keyTabRun'),
    AppStrings.runAndDebug,
    Icons.play_arrow_outlined,
    shortcut: AppShortcut.runAndDebug,
  );

  @override
  final Key key;

  @override
  final String label;

  @override
  final IconData icon;

  @override
  final SingleActivator shortcut;

  const LeftPanelTab(this.key, this.label, this.icon, {required this.shortcut});

  @override
  String? get svgAsset => null;

  /// The tab's tooltip: its [label] and [shortcut].
  @override
  String get tooltip => ShortcutHelpEntry.tooltip(label, shortcut);
}
