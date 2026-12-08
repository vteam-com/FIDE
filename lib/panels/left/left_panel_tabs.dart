import 'package:fide/panels/left/execute_panel.dart';
import 'package:fide/panels/left/folder_panel.dart';
import 'package:fide/panels/left/git_panel.dart';
import 'package:fide/panels/left/organized_panel.dart';
import 'package:fide/panels/left/packages_panel.dart';
import 'package:fide/panels/left/search_panel.dart';
import 'package:fide/panels/left/test_panel.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/package_updates_notifier.dart';
import 'package:fide/providers/panel_tab_badges.dart';
import 'package:fide/widget_services/project_scoped.dart';
import 'package:fide/widget_services/test_runs.dart';
import 'package:fide/widgets/panel_tab_spec.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the left panel shows under each [LeftPanelTab], in tab order.
final List<PanelTabSpec<LeftPanelTab>> leftPanelTabs = [
  PanelTabSpec(LeftPanelTab.folder, build: FolderPanel.new),
  PanelTabSpec(LeftPanelTab.organized, build: OrganizedPanel.new),
  PanelTabSpec(
    LeftPanelTab.packages,
    build: PackagesPanel.new,
    // Read through follow: the header never starts the check
    badge: follow(
      packageUpdatesProvider,
      (updates) => updates.value?.toReview.length ?? 0,
      none: 0,
    ),
    busy: followBusy(packageUpdatesProvider, (updates) => updates.isLoading),
  ),
  PanelTabSpec(
    LeftPanelTab.git,
    build: () => ProjectScoped((path) => GitPanel(projectPath: path)),
    badge: gitChangeCountProvider,
  ),
  PanelTabSpec(
    LeftPanelTab.search,
    build: () => ProjectScoped((path) => SearchPanel(projectPath: path)),
  ),
  PanelTabSpec(
    LeftPanelTab.run,
    build: ExecutePanel.new,
    busy: commandRunnerProvider.select(
      (runs) => runs.isAnyBusy(ExecutePanel.actionIds),
    ),
  ),
  PanelTabSpec(
    LeftPanelTab.test,
    build: () => ProjectScoped((path) => TestPanel(projectPath: path)),
    busy: TestRuns.coverageBusyProvider,
  ),
];
