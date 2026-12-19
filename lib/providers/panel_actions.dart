import 'dart:async';

import 'package:fide/models/bottom_view.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/folder_view.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/active_editor.dart';
import 'package:fide/providers/analyzer_review_notifier.dart';
import 'package:fide/providers/analyzer_tab_providers.dart';
import 'package:fide/providers/bottom_view_notifier.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/folder_view_notifier.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/provider_read.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/providers/selected_platform_notifier.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/providers/side_panel.dart';
import 'package:fide/providers/test_view_notifier.dart';
import 'package:fide/providers/ui_state_providers.dart';

/// Shows [panel] at its own size when hidden, or hides it; when [large]
/// (an ⌥-click), shows it expanded to its largest instead, or back at its
/// own size when it shows so already. A shown panel becomes the active
/// one; hiding the active panel makes the editor area active.
void togglePanelVisible(
  ProviderRead read,
  SidePanel panel, {
  bool large = false,
}) {
  final visible = panel.visibleProvider;
  final expanded = panel.expandedProvider;
  final shown = read(visible);
  if (shown && !large) {
    read(visible.notifier).set(false);
    if (read(activePanelProvider) == panel) {
      read(activePanelProvider.notifier).set(null);
    }
    return;
  }
  read(expanded.notifier).set(large && !(shown && read(expanded)));
  _show(read, panel);
}

/// Switches [panel] between its own size and expanded to its largest,
/// keeping it shown.
void togglePanelExpanded(ProviderRead read, SidePanel panel) {
  final expanded = panel.expandedProvider;
  read(expanded.notifier).set(!read(expanded));
}

/// Shows the left panel's next tab, looping back to the first.
void nextLeftPanelTab(ProviderRead read) => _nextTab(
  read,
  LeftPanelTab.values,
  activeLeftPanelTabProvider,
  SidePanel.left,
);

/// Shows the right panel's next tab, looping back to the first.
void nextRightPanelTab(ProviderRead read) => _nextTab(
  read,
  RightPanelTab.values,
  activeRightPanelTabProvider,
  SidePanel.right,
);

/// Shows the left panel on [tab] and makes it the active panel, reading
/// its state with [read] (a `read`).
void showLeftPanelTab(ProviderRead read, LeftPanelTab tab) {
  _show(read, SidePanel.left);
  read(activeLeftPanelTabProvider.notifier).set(tab);
}

/// Shows the Run & Debug tab on [platform], from whichever tab and
/// platform show, as a pause or a widget tapped in [platform]'s app asks.
void showRunTabOn(ProviderRead read, FlutterPlatform platform) {
  showLeftPanelTab(read, LeftPanelTab.run);
  unawaited(read(selectedPlatformProvider.notifier).select(platform));
}

/// Shows the left panel on [tab], as its View menu item does; the Search
/// tab also focuses its input, seeded with the active editor's selection.
void switchLeftPanelTab(ProviderRead read, LeftPanelTab tab) {
  if (tab == LeftPanelTab.search) {
    read(projectSearchRequestProvider.notifier)
        .set(read(activeEditorProvider).searchSeed);
  }
  showLeftPanelTab(read, tab);
}

/// Shows the file at [path] in the left panel's Explorer, its folders
/// expanded and its row highlighted.
void revealInExplorer(ProviderRead read, String path) {
  showLeftPanelTab(read, LeftPanelTab.folder);
  read(explorerRevealPathProvider.notifier).set(path);
}

/// Shows the left panel's Explorer tab on [view], as the View menu's
/// Organized item does.
void showFolderView(ProviderRead read, FolderView view) {
  read(folderViewProvider.notifier).select(view);
  showLeftPanelTab(read, LeftPanelTab.folder);
}

/// Shows the file at [path] in the Explorer tab's Organized view, in the
/// group it belongs to, opened, its row highlighted.
void revealInOrganized(ProviderRead read, String path) {
  showFolderView(read, FolderView.organized);
  read(organizedRevealPathProvider.notifier).set(path);
}

/// Shows the Analyzer tab on the first review listing the file at
/// [path], its first finding there scrolled into view; nothing when no
/// review the tab has run lists it.
void revealInAnalyzer(ProviderRead read, String path) {
  final review = read(analyzerFindingFilesProvider)[path];
  if (review == null) return;
  showRightPanelTab(read, RightPanelTab.analyzer);
  read(analyzerReviewProvider.notifier).select(review);
  read(analyzerRevealPathProvider.notifier).set(path);
}

/// Shows the bottom panel on [view], without making it the active panel,
/// as a build or run starting shows its output.
void showBottomView(ProviderRead read, BottomView view) {
  read(bottomViewProvider.notifier).select(view);
  read(SidePanel.bottom.visibleProvider.notifier).set(true);
}

/// Shows the settings screen in place of the window's view, or returns
/// from it to the view it replaced when [visible] is false: the Settings
/// menu item, its shortcut, the title bar's gear and close buttons and
/// Escape all go through it.
void showSettings(ProviderRead read, {bool visible = true}) =>
    read(settingsVisibleProvider.notifier).set(visible);

/// Shows [view] in the center panel.
void showCenterView(ProviderRead read, CenterView view) {
  read(centerViewProvider.notifier).set(view);
}

/// Shows the project's quality: the overview in the center panel and the
/// Test tab's Quality view in the left panel, as the title bar's score
/// does.
void showProjectQuality(ProviderRead read) {
  showCenterView(read, CenterView.overview);
  read(testViewProvider.notifier).select(TestView.quality);
  showLeftPanelTab(read, LeftPanelTab.test);
}

/// Closes the center view, showing the editor or the project overview.
void closeCenterView(ProviderRead read) {
  read(centerViewProvider.notifier).set(null);
}

/// Shows the right panel on [tab] and makes it the active panel, reading
/// its state with [read] (a `read`).
void showRightPanelTab(ProviderRead read, RightPanelTab tab) {
  _show(read, SidePanel.right);
  read(activeRightPanelTabProvider.notifier).set(tab);
}

/// Makes [panel] the [activePanelProvider], so the workspace gradient
/// follows a keyboard shortcut or menu command as it follows a click.
void _activate(ProviderRead read, SidePanel panel) {
  read(activePanelProvider.notifier).set(panel);
}

/// Shows [panel] when hidden and makes it the active panel.
void _show(ProviderRead read, SidePanel panel) {
  read(panel.visibleProvider.notifier).set(true);
  _activate(read, panel);
}

/// Shows the tab of [tabs] after the [active] one, looping back to the
/// first, in its [panel], shown and made active.
void _nextTab<T extends Enum>(
  ProviderRead read,
  List<T> tabs,
  SettableProvider<T> active,
  SidePanel panel,
) {
  _show(read, panel);
  read(active.notifier).set(tabs[(read(active).index + 1) % tabs.length]);
}
