import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/panel_tab_badges.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/test_view_notifier.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/widget_services/command_action_buttons.dart';
import 'package:fide/widget_services/command_output.dart';
import 'package:fide/widget_services/coverage_refresh_button.dart';
import 'package:fide/widget_services/coverage_view.dart';
import 'package:fide/widget_services/project_refresh_button.dart';
import 'package:fide/widget_services/quality_view.dart';
import 'package:fide/widget_services/test_runs.dart';
import 'package:fide/widgets/panel_action.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/sub_tab_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The left panel's Test tab, the one place verifying the project: its
/// views as sub tabs atop, Quality, the project's quality score and what
/// `dart analyze` printed ([QualityView]), Tests running
/// the project's tests, or a kind of them, and checking how they are
/// organized ([TestRuns], which keep going while the panel is hidden), and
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
            TestView.tests => 0,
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
                  actions: _actions(context, ref),
                  logKey: TestRuns.logKey,
                ),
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

  /// The test actions.
  List<PanelAction> _actions(BuildContext context, WidgetRef ref) {
    /// Runs `flutter test` on the files [select] picks (every test, with
    /// coverage, when it is null) as action [id].
    void runTests(String id, {TestSelection? select}) =>
        TestRuns.run(context, ref, projectPath, id, select: select);

    return [
      PanelAction(
        id: TestRuns.allTestsId,
        title: TestStrings.runAllTests,
        description: TestStrings.runAllTestsDescription,
        details: TestStrings.runAllTestsDetails,
        icon: AppIcon.play,
        onRun: () => runTests(TestRuns.allTestsId),
      ),
      PanelAction(
        id: TestRuns.affectedTestsId,
        title: TestStrings.runAffectedTests,
        description: TestStrings.runAffectedTestsDescription,
        details: TestStrings.runAffectedTestsDetails,
        icon: Icons.playlist_play,
        onRun: () => TestRuns.runAffected(context, ref, projectPath),
      ),
      PanelAction(
        id: TestRuns.unitTestsId,
        title: TestStrings.unitTests,
        description: TestStrings.unitTestsDescription,
        details: TestStrings.unitTestsDetails,
        icon: Icons.science,
        onRun: () =>
            runTests(TestRuns.unitTestsId, select: (suite) => suite.unitTests),
      ),
      PanelAction(
        id: TestRuns.widgetTestsId,
        title: TestStrings.widgetTests,
        description: TestStrings.widgetTestsDescription,
        details: TestStrings.widgetTestsDetails,
        icon: Icons.widgets,
        onRun: () => runTests(
          TestRuns.widgetTestsId,
          select: (suite) => suite.widgetTests,
        ),
      ),
      PanelAction(
        id: TestRuns.validateId,
        title: TestStrings.validateTests,
        description: TestStrings.validateTestsDescription,
        details: TestStrings.validateTestsDetails,
        icon: Icons.fact_check,
        onRun: () => _validateTestStructure(ref),
      ),
    ];
  }

  /// Reports how the project's tests are organized.
  Future<void> _validateTestStructure(WidgetRef ref) {
    final tests = ref.read(testRunnerProvider);
    return ref
        .read(commandRunnerProvider.notifier)
        .run(
          TestRuns.validateId,
          logKey: TestRuns.logKey,
          startMessages: const [],
          command: (output) => tests.reportStructure(projectPath, output),
          successMessage: TestStrings.testStructureValidated,
          failureMessage: (_) => TestStrings.noTestDirectory,
          errorPrefix: TestStrings.testStructureError,
        );
  }
}
