import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/test_results_notifier.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/test_event_reader.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/panel_action.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The test runs of a project, one at a time, owned by
/// [commandRunnerProvider] so they keep going while their panel is
/// hidden: the Test tab's actions, and Run All Tests from the Coverage
/// view's Refresh, the one run measuring coverage.
abstract final class TestRuns {
  /// Key of the log every test run writes to.
  static const String logKey = 'test';

  /// Id of the run of every test, with coverage.
  static const String allTestsId = 'run_all_tests';

  /// Id of the run of the tests the uncommitted changes can break.
  static const String affectedTestsId = 'run_affected_tests';

  /// Id of the run of the unit tests.
  static const String unitTestsId = 'run_unit_tests';

  /// Id of the run of the widget tests.
  static const String widgetTestsId = 'run_widget_tests';

  /// Id of the run of the test files holding a failure.
  static const String failedTestsId = 'run_failed_tests';

  /// Id of the check of the test structure.
  static const String validateId = 'check_test_structure';

  /// Every test run: one runs at a time.
  static const List<String> ids = [
    allTestsId,
    affectedTestsId,
    unitTestsId,
    widgetTestsId,
    failedTestsId,
    validateId,
  ];

  /// Whether a test run is busy, ringing the tabs showing its work.
  static final busyProvider = commandRunnerProvider.select(
    (runs) => runs.isAnyBusy(ids),
  );

  /// Whether coverage is being measured or read, ringing the Test tab: a
  /// test run, or the read of its report, followed without starting it.
  static final coverageBusyProvider = Provider<bool>(
    (ref) => ref.watch(busyProvider) || ref.watch(_coverageReadProvider),
  );

  /// Whether the coverage report is being read, once something else
  /// started reading it.
  static final _coverageReadProvider = followBusy(
    coverageProvider,
    (read) => read.isLoading,
  );

  /// Runs `flutter test` in [projectPath] as run [id], on the files
  /// [select] picks from the suite (every test, with coverage, when null),
  /// its results shown as they come ([testResultsProvider]) and its
  /// outcome told in a message bar; one test run at a time.
  static Future<void> run(
    BuildContext context,
    WidgetRef ref,
    String projectPath,
    String id, {
    TestSelection? select,
  }) async {
    final tests = ref.read(testRunnerProvider);
    // Outlives the panel, which may close while the tests run
    final container = ProviderScope.containerOf(context, listen: false);
    final started = await _run(
      context,
      ref,
      id,
      startMessage: TestStrings.runningFlutterTestValue(
        select == null ? TestStrings.withCoverage : '',
      ),
      command: (output, onEvent) =>
          tests.run(projectPath, output, select: select, onEvent: onEvent),
      successMessage: TestStrings.testsCompletedSuccessfully,
    );
    // Even a failed run writes the report
    if (started && select == null) container.invalidate(coverageProvider);
  }

  /// Runs again the test files of [projectPath] holding a failure of the
  /// last run, telling the outcome in a message bar.
  static Future<void> runFailed(
    BuildContext context,
    WidgetRef ref,
    String projectPath,
  ) {
    final paths = ProjectPaths(projectPath);
    final failed = [
      for (final path
          in ref.read(testResultsProvider)?.failedFiles ?? const <String>{})
        paths.relativeOf(path),
    ];
    return run(context, ref, projectPath, failedTestsId, select: (_) => failed);
  }

  /// Runs the tests of [projectPath] its changes can break, telling the
  /// outcome in a message bar, then reads the coverage they measured
  /// again of the files changed.
  static Future<void> runAffected(
    BuildContext context,
    WidgetRef ref,
    String projectPath,
  ) async {
    final tests = ref.read(affectedTestRunnerProvider);
    // Outlives the panel, which may close while the tests run
    final container = ProviderScope.containerOf(context, listen: false);
    final started = await _run(
      context,
      ref,
      affectedTestsId,
      startMessage: TestStrings.runAffectedTests,
      command: (output, onEvent) =>
          tests.run(projectPath, output, onEvent: onEvent),
      successMessage: TestStrings.noAffectedTestFailed,
    );
    if (started) container.invalidate(coverageProvider);
  }

  /// Runs [command] as run [id], its log opening with [startMessage], and
  /// tells its outcome in a message bar, [successMessage] once it
  /// succeeded; false, only saying so, while another test run goes on.
  static Future<bool> _run(
    BuildContext context,
    WidgetRef ref,
    String id, {
    required String startMessage,
    required Future<int> Function(BuildOutput output, TestEventListener onEvent)
    command,
    required String successMessage,
  }) async {
    if (ref.read(commandRunnerProvider).isAnyRunning(ids)) {
      MessageBox.showInfo(context, TestStrings.testsAreAlreadyRunning);
      return false;
    }
    final results = ref.read(testResultsProvider.notifier);
    final container = ProviderScope.containerOf(context, listen: false);
    final succeeded = await ref
        .read(commandRunnerProvider.notifier)
        .run(
          id,
          logKey: logKey,
          startMessages: [startMessage],
          command: (output) =>
              results.follow((onEvent) => command(output, onEvent)),
          successMessage: successMessage,
          failureMessage: TestStrings.testsFailedWithExitCodeExitCode,
          errorPrefix: TestStrings.testError,
        );
    if (!context.mounted) return true;
    final summary = container.read(testResultsProvider)?.summary;
    if (succeeded) {
      MessageBox.showSuccess(context, summary ?? successMessage);
    } else {
      MessageBox.showError(context, summary ?? TestStrings.someTestsFailed);
    }
    return true;
  }

  /// Runs every test in [projectPath], measuring coverage.
  static Future<void> runAll(
    BuildContext context,
    WidgetRef ref,
    String projectPath,
  ) => run(context, ref, projectPath, allTestsId);

  /// The Test tab's actions on the project at [projectPath], their
  /// messages over [context]; the command palette offers them too.
  static List<PanelAction> actionsFor(
    BuildContext context,
    WidgetRef ref,
    String projectPath,
  ) {
    /// Runs `flutter test` on the files [select] picks (every test, with
    /// coverage, when it is null) as action [id].
    void runTests(String id, {TestSelection? select}) =>
        run(context, ref, projectPath, id, select: select);

    return [
      PanelAction(
        id: allTestsId,
        title: TestStrings.runAllTests,
        description: TestStrings.runAllTestsDescription,
        details: TestStrings.runAllTestsDetails,
        icon: AppIcon.play,
        onRun: () => runTests(allTestsId),
      ),
      PanelAction(
        id: affectedTestsId,
        title: TestStrings.runAffectedTests,
        description: TestStrings.runAffectedTestsDescription,
        details: TestStrings.runAffectedTestsDetails,
        icon: AppIcon.runAffected,
        onRun: () => runAffected(context, ref, projectPath),
      ),
      PanelAction(
        id: unitTestsId,
        title: TestStrings.unitTests,
        description: TestStrings.unitTestsDescription,
        details: TestStrings.unitTestsDetails,
        icon: Icons.science,
        onRun: () => runTests(unitTestsId, select: (suite) => suite.unitTests),
      ),
      PanelAction(
        id: widgetTestsId,
        title: TestStrings.widgetTests,
        description: TestStrings.widgetTestsDescription,
        details: TestStrings.widgetTestsDetails,
        icon: Icons.widgets,
        onRun: () =>
            runTests(widgetTestsId, select: (suite) => suite.widgetTests),
      ),
      PanelAction(
        id: validateId,
        title: TestStrings.validateTests,
        description: TestStrings.validateTestsDescription,
        details: TestStrings.validateTestsDetails,
        icon: Icons.fact_check,
        onRun: () => _validateTestStructure(ref, projectPath),
      ),
    ];
  }

  /// Reports how the tests of [projectPath] are organized.
  static Future<void> _validateTestStructure(
    WidgetRef ref,
    String projectPath,
  ) {
    final tests = ref.read(testRunnerProvider);
    return ref
        .read(commandRunnerProvider.notifier)
        .run(
          validateId,
          logKey: logKey,
          startMessages: const [],
          command: (output) => tests.reportStructure(projectPath, output),
          successMessage: TestStrings.testStructureValidated,
          failureMessage: (_) => TestStrings.noTestDirectory,
          errorPrefix: TestStrings.testStructureError,
        );
  }
}
