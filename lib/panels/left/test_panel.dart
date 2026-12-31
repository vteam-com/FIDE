import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/panel_tab_badges.dart';
import 'package:fide/providers/test_results_notifier.dart';
import 'package:fide/providers/test_view_notifier.dart';
import 'package:fide/widget_services/command_action_buttons.dart';
import 'package:fide/widget_services/command_output.dart';
import 'package:fide/widget_services/coverage_refresh_button.dart';
import 'package:fide/widget_services/coverage_view.dart';
import 'package:fide/widget_services/project_refresh_button.dart';
import 'package:fide/widget_services/quality_view.dart';
import 'package:fide/widget_services/test_results_view.dart';
import 'package:fide/widget_services/test_runs.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/sub_tab_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The left panel's Test tab, the one place verifying the project: its
/// views as sub tabs atop, Quality, the project's quality score and what
/// `dart analyze` printed ([QualityView]), Tests running
/// the project's tests, or a kind of them, and checking how they are
/// organized ([TestRuns], which keep going while the panel is hidden),
/// with the results as they come ([TestResultsView]), and
/// Coverage, the coverage of the last full run and the path to complete it
/// ([CoverageView]).
class TestPanel extends ConsumerWidget {
  /// Folder of the project whose tests run.
  final String projectPath;

  /// Creates the panel for the project at [projectPath].
  const TestPanel({super.key, required this.projectPath});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(testViewProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SubTabBar<TestView>(
          values: TestView.values,
          selected: shown,
          count: (view) => switch (view) {
            TestView.quality => ref.watch(qualityIssueCountProvider),
            TestView.tests => ref.watch(
              testResultsProvider.select((results) => results?.failed ?? 0),
            ),
            TestView.coverage => ref.watch(
              coverageProvider.select(
                (report) => report.value?.gaps.length ?? 0,
              ),
            ),
          },
          onSelected: ref.read(testViewProvider.notifier).select,
          actions: [
            if (shown == TestView.quality)
              // The Test tab rings while the project's quality is analyzed
              const ProjectRefreshButton(isRinged: true),
            if (shown == TestView.coverage) const CoverageRefreshButton(),
          ],
        ),
        Expanded(
          child: switch (shown) {
            TestView.quality => const QualityView(),
            TestView.tests => PanelScrollView(
              children: [
                CommandActionButtons(
                  actions: TestRuns.actionsFor(context, ref, projectPath),
                  logKey: TestRuns.logKey,
                ),
                TestResultsView(projectPath),
                const CommandOutput(
                  logKey: TestRuns.logKey,
                  errorSource: TestStrings.aiErrorsOfTests,
                ),
              ],
            ),
            TestView.coverage => const CoverageView(),
          },
        ),
      ],
    );
  }
}
