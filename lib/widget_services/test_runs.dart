import 'package:fide/constants/app_strings.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/widgets/message_box.dart';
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

  /// Id of the run of the unit tests.
  static const String unitTestsId = 'run_unit_tests';

  /// Id of the run of the widget tests.
  static const String widgetTestsId = 'run_widget_tests';

  /// Id of the check of the test structure.
  static const String validateId = 'check_test_structure';

  /// Every test run: one runs at a time.
  static const List<String> ids = [
    allTestsId,
    unitTestsId,
    widgetTestsId,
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
  /// telling the outcome in a message bar; one test run at a time.
  static Future<void> run(
    BuildContext context,
    WidgetRef ref,
    String projectPath,
    String id, {
    TestSelection? select,
  }) async {
    final runner = ref.read(commandRunnerProvider.notifier);
    if (ref.read(commandRunnerProvider).isAnyRunning(ids)) {
      MessageBox.showInfo(context, TestStrings.testsAreAlreadyRunning);
      return;
    }
    final tests = ref.read(testRunnerProvider);
    // Outlives the panel, which may close while the tests run
    final container = ProviderScope.containerOf(context, listen: false);

    final succeeded = await runner.run(
      id,
      logKey: logKey,
      startMessages: [
        TestStrings.runningFlutterTestValue(
          select == null ? TestStrings.withCoverage : '',
        ),
      ],
      command: (output) => tests.run(projectPath, output, select: select),
      successMessage: TestStrings.testsCompletedSuccessfully,
      failureMessage: (exitCode) =>
          TestStrings.testsFailedWithExitCodeExitCode(exitCode),
      errorPrefix: TestStrings.testError,
    );
    // Even a failed run writes the report
    if (select == null) container.invalidate(coverageProvider);
    if (!context.mounted) return;
    if (succeeded) {
      MessageBox.showSuccess(context, TestStrings.testsCompletedSuccessfully);
    } else {
      MessageBox.showError(context, TestStrings.someTestsFailed);
    }
  }

  /// Runs every test in [projectPath], measuring coverage.
  static Future<void> runAll(
    BuildContext context,
    WidgetRef ref,
    String projectPath,
  ) => run(context, ref, projectPath, allTestsId);
}
