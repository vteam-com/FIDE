import 'package:fide/panels/right/ai_panel.dart';
import 'package:fide/panels/right/analyzer_panel.dart';
import 'package:fide/panels/right/info_panel.dart';
import 'package:fide/panels/right/preview_panel.dart';
import 'package:fide/panels/right/strings_panel.dart';
import 'package:fide/providers/ai_panel_busy_provider.dart';
import 'package:fide/providers/analyzer_tab_providers.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/preview_code_actions.dart';
import 'package:fide/providers/preview_controller.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/widget_services/project_scoped.dart';
import 'package:fide/widgets/panel_tab_spec.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the right panel shows under each [RightPanelTab], in tab order.
final List<PanelTabSpec<RightPanelTab>> rightPanelTabs = [
  PanelTabSpec(RightPanelTab.info, build: InfoPanel.new),
  PanelTabSpec(
    RightPanelTab.preview,
    build: PreviewPanel.new,
    busy: _previewBusy,
  ),
  PanelTabSpec(
    RightPanelTab.strings,
    build: () => ProjectScoped((_ /* projectPath */) => const StringsPanel()),
    badge: stringsTabCountProvider,
  ),
  PanelTabSpec(
    RightPanelTab.analyzer,
    build: () => ProjectScoped((path) => AnalyzerPanel(projectPath: path)),
    badge: analyzerFindingCountProvider,
    busy: analyzerBusyProvider,
  ),
  PanelTabSpec(RightPanelTab.ai, build: AIPanel.new, busy: aiPanelBusyProvider),
];

/// Whether the Preview tab's work runs, through [followBusy], never
/// starting it: the host starting or reloading, or previews being written.
final Provider<bool> _previewBusy = Provider<bool>(
  (ref) => ref.watch(_previewHostBusy) || ref.watch(_previewsGenerating),
);

/// Whether the preview host is scanning, starting or reloading.
final Provider<bool> _previewHostBusy = followBusy(
  previewControllerProvider,
  (preview) => preview.isBusy,
);

/// Whether previews are being written for the file shown.
final Provider<bool> _previewsGenerating = followBusy(
  previewCodeActionsProvider,
  (generation) => generation.isGenerating,
);
