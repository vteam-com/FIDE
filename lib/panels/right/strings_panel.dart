import 'package:fide/models/localization_status.dart';
import 'package:fide/models/strings_view.dart';
import 'package:fide/panels/right/localization/localization_panel.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/localization_controller.dart';
import 'package:fide/providers/strings_view_notifier.dart';
import 'package:fide/widget_services/analysis_refresh_button.dart';
import 'package:fide/widget_services/spelling_card.dart';
import 'package:fide/widgets/no_project_placeholder.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/refresh_button.dart';
import 'package:fide/widgets/sub_tab_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The right panel's Strings tab: its views as sub tabs atop, each with
/// its count and a Refresh, then the view picked: the project's
/// localization ([LocalizationPanel]) or its spelling ([SpellingCard]).
class StringsPanel extends ConsumerStatefulWidget {
  /// Creates the panel.
  const StringsPanel({super.key});

  @override
  ConsumerState<StringsPanel> createState() => _StringsPanelState();
}

class _StringsPanelState extends ConsumerState<StringsPanel> {
  @override
  void initState() {
    super.initState();
    ref.read(stringsViewProvider.notifier).load();
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(currentProjectPathProvider) == null) {
      return const NoProjectPlaceholder();
    }
    final shown = ref.watch(stringsViewProvider);
    final spelling = ref.watch(spellingProvider);
    final localization = ref.watch(localizationControllerProvider);
    // Its tasks show in their own dialog: Refresh only waits for them
    final checking = localization.status == LocalizationStatus.checking;
    final localizing = checking || localization.isBusy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SubTabBar<StringsView>(
          values: StringsView.values,
          selected: shown,
          count: (view) => switch (view) {
            StringsView.localization => ref.watch(stringIssueCountProvider),
            StringsView.spelling => ref.watch(spellingCountProvider),
          },
          onSelected: ref.read(stringsViewProvider.notifier).select,
          actions: [
            // The ring around Refresh shows the view's check running
            switch (shown) {
              StringsView.localization => RefreshButton(
                busy: checking,
                onPressed: localizing
                    ? null
                    : ref.read(localizationControllerProvider.notifier).reload,
              ),
              StringsView.spelling => AnalysisRefreshButton(spellingProvider),
            },
          ],
        ),
        Expanded(
          child: switch (shown) {
            StringsView.localization => const LocalizationPanel(),
            StringsView.spelling => ProjectAnalysisView(
              analysis: spelling,
              loadingMessage: 'Checking the spelling…',
              // Refresh's ring shows it meanwhile
              isRinged: true,
              builder: (report) => report == null
                  ? const SizedBox.shrink()
                  : PanelScrollView(
                      children: [SpellingCard(report, isExpanded: true)],
                    ),
            ),
          },
        ),
      ],
    );
  }
}
