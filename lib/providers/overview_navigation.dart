import 'dart:async';

import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/strings_view.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/provider_read.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/providers/strings_view_notifier.dart';
import 'package:fide/providers/test_view_notifier.dart';

/// Opens the view or tab reviewing a measure of [kind] in full, as its
/// row of the project overview does: the platforms, the Run & Debug tab,
/// which picks the one to run on.
void reviewOverviewMeasure(ProviderRead read, OverviewMeasureKind kind) {
  switch (kind) {
    case OverviewMeasureKind.code:
    case OverviewMeasureKind.dartAnalyzer:
    case OverviewMeasureKind.setup:
    case OverviewMeasureKind.deadParameters:
      showTestView(read, TestView.quality);
    case OverviewMeasureKind.coverage:
      showTestView(read, TestView.coverage);
    case OverviewMeasureKind.spelling:
      _showStringsView(read, StringsView.spelling);
    case OverviewMeasureKind.localization:
      _showStringsView(read, StringsView.localization);
    case OverviewMeasureKind.packages:
    case OverviewMeasureKind.packageHealth:
      showLeftPanelTab(read, LeftPanelTab.packages);
    case OverviewMeasureKind.accessibility:
      showCenterView(read, CenterView.accessibility);
    case OverviewMeasureKind.architecture:
      showCenterView(read, CenterView.architecture);
    case OverviewMeasureKind.appIcons:
      showCenterView(read, CenterView.appIcons);
    case OverviewMeasureKind.platforms:
      showLeftPanelTab(read, LeftPanelTab.run);
  }
}

/// Shows the left panel's Test tab on [view].
void showTestView(ProviderRead read, TestView view) {
  read(testViewProvider.notifier).select(view);
  showLeftPanelTab(read, LeftPanelTab.test);
}

/// Shows the right panel's Strings tab on [view].
void _showStringsView(ProviderRead read, StringsView view) {
  unawaited(read(stringsViewProvider.notifier).select(view));
  showRightPanelTab(read, RightPanelTab.strings);
}
