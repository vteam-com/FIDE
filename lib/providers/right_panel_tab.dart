import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:fide/providers/panel_tab.dart';
import 'package:material_ui/material_ui.dart';

/// The right panel's tabs, in display order; each value's `index` is its
/// position in the tab bar.
enum RightPanelTab implements PanelTab {
  info(
    Key('keyTabInfo'),
    AppStrings.info,
    AppShortcut.info,
    icon: Icons.info_outline,
  ),
  preview(
    Key('keyTabPreview'),
    AppStrings.preview,
    AppShortcut.preview,
    icon: Icons.preview_outlined,
  ),
  strings(
    Key('keyTabStrings'),
    AppStrings.strings,
    AppShortcut.strings,
    icon: AppIcon.appText,
  ),
  analyzer(
    Key('keyTabAnalyzer'),
    AppStrings.analyzer,
    AppShortcut.analyzer,
    icon: Icons.handyman_outlined,
  ),
  ai(Key('keyTabAI'), 'AI', AppShortcut.ai, svgAsset: 'assets/ollama.svg');

  @override
  final Key key;

  @override
  final String label;

  @override
  final SingleActivator shortcut;

  @override
  final IconData? icon;

  @override
  final String? svgAsset;

  const RightPanelTab(
    this.key,
    this.label,
    this.shortcut, {
    this.icon,
    this.svgAsset,
  });

  /// The tab's tooltip: its [label] and [shortcut].
  @override
  String get tooltip => ShortcutHelpEntry.tooltip(label, shortcut);
}
