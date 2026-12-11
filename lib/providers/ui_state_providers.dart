import 'package:fide/models/app_view_state.dart';
import 'package:fide/models/image_backdrop.dart';
import 'package:fide/providers/app_view_notifier.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/providers/side_panel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:fide/providers/theme_mode_notifier.dart';
export 'package:fide/providers/zoom_notifier.dart';

// UI State Providers - extracted from main.dart for better separation

/// Whether each side panel is shown, by name: [SidePanel.visibleProvider].
final leftPanelVisibleProvider = SidePanel.left.visibleProvider;
final bottomPanelVisibleProvider = SidePanel.bottom.visibleProvider;
final rightPanelVisibleProvider = SidePanel.right.visibleProvider;

/// Whether each side panel is expanded to its largest size, by name:
/// [SidePanel.expandedProvider].
final leftPanelExpandedProvider = SidePanel.left.expandedProvider;
final bottomPanelExpandedProvider = SidePanel.bottom.expandedProvider;
final rightPanelExpandedProvider = SidePanel.right.expandedProvider;

/// Whether the settings screen covers the current view.
final settingsVisibleProvider = settableProvider<bool>((_ /*ref*/) => false);

/// Where the workspace gradient centers: in the middle of the island of
/// the [activePanelProvider] panel, or of the editor area while that panel
/// is hidden, where [islandWindowRectProvider] places it, while the project
/// layout shows; at the window's top center otherwise, the settings screen
/// included. The active panel outlives the settings, so closing them
/// brings the gradient back to it.
final workspaceGradientCenterProvider = Provider<Alignment>((ref) {
  if (ref.watch(settingsVisibleProvider) ||
      ref.watch(appViewProvider) != AppViewState.mainLayout) {
    return Alignment.topCenter;
  }
  final panel = ref.watch(activePanelProvider);
  final shown = panel != null && ref.watch(panel.visibleProvider)
      ? panel
      : null;
  final island = ref.watch(islandWindowRectProvider(shown));
  if (island == null) return Alignment.topCenter;
  return FractionalOffset(island.center.dx, island.center.dy);
});

/// What image previews are drawn on, kept from one image to the next.
final imageBackdropProvider = settableProvider<ImageBackdrop>(
  (_ /*ref*/) => ImageBackdrop.transparent,
);

/// The selected file whose outline its project tree row folds, clicked
/// again once selected; selecting another file unfolds that one's.
final foldedOutlinePathProvider = settableProvider<String?>(
  (_ /*ref*/) => null,
);

/// A file the Explorer is asked to reveal; it clears it once shown.
final explorerRevealPathProvider = settableProvider<String?>(
  (_ /*ref*/) => null,
);

/// A file the Analyzer tab should reveal: the card of its first finding
/// in the review shown scrolled into view; cleared once done.
final analyzerRevealPathProvider = settableProvider<String?>(
  (_ /*ref*/) => null,
);

/// A file the Organized tab should reveal: its sections and folders
/// opened, its row highlighted and scrolled into view; cleared once done.
final organizedRevealPathProvider = settableProvider<String?>(
  (_ /*ref*/) => null,
);

/// The tab shown in the left panel.
final activeLeftPanelTabProvider = settableProvider<LeftPanelTab>(
  (_ /*ref*/) => LeftPanelTab.values.first,
);

/// The tab shown in the right panel.
final activeRightPanelTabProvider = settableProvider<RightPanelTab>(
  (_ /*ref*/) => RightPanelTab.values.first,
);

/// 1-based line of the caret in the active editor, for panels that track it.
final editorCursorLineProvider = settableProvider<int>((_ /*ref*/) => 1);

/// Text the Search panel should search for, waiting to be picked up; the
/// panel focuses its input and clears it once shown. Empty focuses the input
/// without changing its text.
final projectSearchRequestProvider = settableProvider<String?>(
  (_ /*ref*/) => null,
);

/// Each pane's share of the height a `SplitPanes`' open panes share, by
/// pane id, by the split's id: kept, so a dragged split stays where the
/// user left it when its tab is shown again; a pane never dragged takes
/// an even share.
final splitWeightsProvider = settableFamily<Map<String, double>, String>(
  (_ /*ref*/, _ /*id*/) => const {},
);

/// The ids of the panes a `SplitPanes` shows folded to their header, by
/// the split's id: kept, as its shares are; a pane starts open.
final splitFoldsProvider = settableFamily<Set<String>, String>(
  (_ /*ref*/, _ /*id*/) => const {},
);
