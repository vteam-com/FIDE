import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:fide/providers/settable.dart';
import 'package:flutter/widgets.dart';

/// The panel the user last clicked or moved the focus into; null for the
/// editor area between them.
final activePanelProvider = settableProvider<SidePanel?>((_) => null);

/// Whether each [SidePanel] is shown; the left and right ones are at
/// start.
final sidePanelVisibleProvider = settableFamily<bool, SidePanel>(
  (_, panel) => panel.shownAtStart,
);

/// Whether each [SidePanel] is expanded to its largest size; restoring it
/// brings back the size it had.
final sidePanelExpandedProvider = settableFamily<bool, SidePanel>(
  (_, _) => false,
);

/// Where each panel's island, or the editor area's for null, sits in the
/// window, as fractions of its width and height, reported by the island as
/// the layout moves it; null until the island first shows.
final islandWindowRectProvider = settableFamily<Rect?, SidePanel?>(
  (_, _) => null,
);

/// The panels around the editor, in the title bar's order; each one shows
/// or hides from its title-bar button, its View menu item and its
/// [shortcut], and shows large from an ⌥-click on its title-bar button.
enum SidePanel {
  left(AppStrings.left, 'assets/toggle_panel_left.svg', AppShortcut.panelLeft),
  bottom(
    AppStrings.bottom,
    'assets/toggle_panel_bottom.svg',
    AppShortcut.panelBottom,
    shownAtStart: false,
  ),
  right(
    AppStrings.right,
    'assets/toggle_panel_right.svg',
    AppShortcut.panelRight,
  );

  /// Where the panel sits, such as `Left`.
  final String label;

  /// The title-bar button's icon.
  final String asset;

  /// Keys showing or hiding the panel.
  final SingleActivator shortcut;

  /// Whether the panel is shown when the app starts.
  final bool shownAtStart;

  const SidePanel(
    this.label,
    this.asset,
    this.shortcut, {
    this.shownAtStart = true,
  });

  /// The command showing or hiding the panel, as its View menu item reads.
  String get commandLabel => AppStrings.labelPanelShowHide(label);

  /// Whether the panel is expanded to its largest size; restoring it
  /// brings back the size it had.
  SettableProvider<bool> get expandedProvider =>
      sidePanelExpandedProvider(this);

  /// Key the integration tests find the title-bar button by.
  Key get toggleKey => Key('togglePanel$label');

  /// The title-bar button's tooltip: its [commandLabel] and [shortcut],
  /// then the ⌥-click showing the panel large.
  String get tooltip => AppStrings.oltipAltClickLarge(
    ShortcutHelpEntry.tooltip(commandLabel, shortcut),
    ShortcutHelpEntry.alt,
  );

  /// Whether the panel is shown.
  SettableProvider<bool> get visibleProvider => sidePanelVisibleProvider(this);
}
