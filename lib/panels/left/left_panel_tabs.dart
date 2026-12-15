import 'package:fide/panels/left/execute_panel.dart';
import 'package:fide/panels/left/folder_panel.dart';
import 'package:fide/panels/left/git_panel.dart';
import 'package:fide/panels/left/packages_panel.dart';
import 'package:fide/panels/left/search_panel.dart';
import 'package:fide/panels/left/test_panel.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/panel_tab_badges.dart';
import 'package:fide/providers/project_overview_providers.dart';
import 'package:fide/widget_services/project_scoped.dart';
import 'package:fide/widget_services/run_actions.dart';
import 'package:fide/widget_services/test_runs.dart';
import 'package:fide/widgets/panel_tab_spec.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the left panel shows under each [LeftPanelTab], in tab order.
final List<PanelTabSpec<LeftPanelTab>> leftPanelTabs = [
  PanelTabSpec(LeftPanelTab.folder, build: FolderPanel.new),
  PanelTabSpec(
    LeftPanelTab.search,
    build: () => ProjectScoped((path) => SearchPanel(projectPath: path)),
  ),
  PanelTabSpec(
    LeftPanelTab.git,
    build: () => ProjectScoped((path) => GitPanel(projectPath: path)),
    badge: gitChangeCountProvider,
    dot: gitPendingPushProvider,
  ),
  PanelTabSpec(
    LeftPanelTab.packages,
    build: () => ProjectScoped((path) => PackagesPanel(projectPath: path)),
    // Read through follow: the header never starts the check
    badge: follow(
      packageUpdatesProvider,
      (updates) => updates.value?.toReview.length ?? 0,
      none: 0,
    ),
    busy: packagesBusyProvider,
  ),
  PanelTabSpec(
    LeftPanelTab.test,
    build: () => ProjectScoped((path) => TestPanel(projectPath: path)),
    busy: _testBusy,
  ),
  PanelTabSpec(
    LeftPanelTab.run,
    build: () => ProjectScoped((path) => ExecutePanel(projectPath: path)),
    // A paused app waits on the user, from whichever tab shows
    badge: debugPausedCountProvider,
    busy: RunActions.busyProvider,
  ),
];

/// Whether the Test tab's work runs, through [followBusy], never starting
/// it: a test run or the read of the coverage report, or the analysis of
/// the project's quality its Quality view shows.
final Provider<bool> _testBusy = Provider<bool>(
  (ref) => ref.watch(TestRuns.coverageBusyProvider) || ref.watch(_qualityBusy),
);

/// Whether the project's quality is being analyzed.
final Provider<bool> _qualityBusy = followBusy(
  projectQualityBusyProvider,
  (busy) => busy,
);
