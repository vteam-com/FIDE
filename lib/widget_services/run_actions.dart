import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/app_run_mode.dart';
import 'package:fide/models/bottom_view.dart';
import 'package:fide/models/build_failure.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/debug_readiness_provider.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/widgets/panel_action.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Run & Debug tab's actions on the open project, one set per
/// platform: Clean, each build, Run (in release mode), Profile and Debug,
/// with the help each shows, their output in the bottom panel, shown as one starts.
/// Each platform's builds and runs have their own ids
/// ([FlutterPlatform.actionIdOf]), so several platforms run at once, such
/// as iOS and macOS debugged side by side; Clean, emptying the project's
/// build folder, is one for all. Their runs belong to
/// [commandRunnerProvider], so they keep going while the tab is hidden; as
/// [TestRuns] are the Test tab's.
abstract final class RunActions {
  /// Id of the action cleaning the project.
  static const String _cleanId = 'clean';

  /// Prefix of each platform's log key.
  static const String _logKeyPrefix = 'execute_';

  /// Names the action running a failed build's fix, before the
  /// platform's name in its id.
  static const String _fixAction = 'fix_build';

  /// Every action of the tab, for any platform.
  static final Set<String> ids = {
    _cleanId,
    for (final platform in FlutterPlatform.values) ...[
      for (final build in platform.buildActions) build.id,
      platform.runActionId,
      platform.profileActionId,
      platform.debugActionId,
      platform.actionIdOf(_fixAction),
    ],
  };

  /// Whether a Run & Debug tab action is busy, ringing the tab.
  static final busyProvider = commandRunnerProvider.select(
    (runs) => runs.isAnyBusy(ids),
  );

  /// Whether Clean runs, from the Run & Debug tab or elsewhere.
  static final cleaningProvider = commandRunnerProvider.select(
    (runs) => runs.isRunning(_cleanId),
  );

  /// Cleans the project as the Run & Debug tab's Clean does, the same
  /// action, into the log of the platform picked there; completes once
  /// it ends.
  static Future<void> clean(WidgetRef ref) =>
      _clean(ref, ref.read(selectedPlatformProvider));

  /// Whether the Debug action of a platform is starting or running its
  /// app.
  static final debugRunningProvider = Provider.family<bool, FlutterPlatform>(
    (ref, platform) => ref.watch(
      commandRunnerProvider.select(
        (runs) => runs.isRunning(platform.debugActionId),
      ),
    ),
  );

  /// The title bar's Play button: shows the Run & Debug tab, then runs
  /// Debug on its platform, as its button there does, when
  /// [debugReadinessProvider] says it can start; the tab tells why it
  /// can't otherwise.
  static Future<void> startDebugging(WidgetRef ref) async {
    showLeftPanelTab(ref.read, LeftPanelTab.run);
    final readiness = ref.read(debugReadinessProvider);
    if (readiness == null || !readiness.canStart) return;
    await _runApp(ref, readiness.platform, AppRunMode.debug);
  }

  /// The service building, running and cleaning the project.
  static FlutterBuildService _buildService(WidgetRef ref) =>
      ref.read(flutterBuildServiceProvider);

  /// The actions offered for [platform], run through [ref]: Clean on any
  /// platform, as it builds nothing; the others only when [canBuild], the
  /// project configuring [platform] and the computer building it.
  static List<PanelAction> actionsFor(
    WidgetRef ref,
    FlutterPlatform platform, {
    required bool canBuild,
  }) => [
    PanelAction(
      id: _cleanId,
      icon: AppIcon.clean,
      title: AppStrings.clean,
      description: AppStrings.cleanDescription,
      details: RunStrings.cleanDetails,
      onRun: () => _clean(ref, platform),
    ),
    for (final build in platform.buildActions)
      PanelAction(
        id: build.id,
        icon: build.icon,
        title: build.title,
        description: build.description,
        details: build.details,
        onRun: canBuild
            ? () => _build(ref, build.id, platform, target: build.target)
            : null,
      ),
    PanelAction(
      id: platform.runActionId,
      icon: Icons.rocket_launch_rounded,
      title: RunStrings.run,
      description: RunStrings.runDescription,
      details: RunStrings.runDetails,
      onRun: canBuild ? () => _runApp(ref, platform, AppRunMode.release) : null,
    ),
    PanelAction(
      id: platform.profileActionId,
      icon: Icons.speed,
      title: RunStrings.profile,
      description: RunStrings.profileDescription,
      details: RunStrings.profileDetails,
      onRun: canBuild ? () => _runApp(ref, platform, AppRunMode.profile) : null,
    ),
    PanelAction(
      id: platform.debugActionId,
      icon: AppIcon.play,
      title: RunStrings.debug,
      description: RunStrings.debugDescription,
      details: RunStrings.debugDetails,
      onRun: canBuild ? () => _runApp(ref, platform, AppRunMode.debug) : null,
    ),
  ];

  /// Builds [platform] as [target] (its default when null) as action [id].
  static Future<void> _build(
    WidgetRef ref,
    String id,
    FlutterPlatform platform, {
    String? target,
  }) {
    final label = target ?? platform.buildTargets.first;
    return _runProjectAction(
      ref,
      id,
      platform,
      startMessages: [RunStrings.buildingFor(label)],
      command: (projectPath, output) =>
          _buildService(ref)
              .build(projectPath, platform, output, target: target),
      successMessage: RunStrings.buildSucceededFor(label),
      failureMessage: RunStrings.buildFailedWith,
      errorPrefix: RunStrings.buildError,
    );
  }

  /// Runs the fix code knows for [cause] of [platform]'s failed build, as
  /// the console's fix button does, into the platform's log, as a build:
  /// its errors, when it fails, are read again for the next fix.
  static Future<void> fixBuild(
    WidgetRef ref,
    FlutterPlatform platform,
    BuildFailureCause cause,
  ) => _runProjectAction(
    ref,
    platform.actionIdOf(_fixAction),
    platform,
    startMessages: [RunStrings.fixingBuild(cause.fixLabel)],
    command: (projectPath, output) =>
        ref.read(buildFixerProvider).fix(projectPath, cause, platform, output),
    successMessage: cause.succeeded,
    failureMessage: (exitCode) =>
        RunStrings.buildFixFailedWith(cause.fixLabel, exitCode),
    errorPrefix: RunStrings.buildFixError,
  );

  /// Cleans the project. The panel only offers it for platforms the
  /// project has and the host can build.
  static Future<void> _clean(WidgetRef ref, FlutterPlatform platform) =>
      _runProjectAction(
        ref,
        _cleanId,
        platform,
        startMessages: [RunStrings.cleaningProject],
        // A failed clean throws, so reaching the end means success
        command: (projectPath, output) async {
          await _buildService(ref).clean(projectPath, output);
          return 0;
        },
        successMessage: RunStrings.projectCleaned,
        failureMessage: RunStrings.cleanFailedWith,
        errorPrefix: RunStrings.cleanError,
      );

  /// Key of the log of [platform]'s actions: every platform keeps its own
  /// output.
  static String logKeyOf(FlutterPlatform platform) =>
      '$_logKeyPrefix${platform.name}';

  /// Runs the app on [platform] in [mode], as the platform's Debug,
  /// Profile or Run action.
  static Future<void> _runApp(
    WidgetRef ref,
    FlutterPlatform platform,
    AppRunMode mode,
  ) => _runProjectAction(
    ref,
    switch (mode) {
      AppRunMode.debug => platform.debugActionId,
      AppRunMode.profile => platform.profileActionId,
      AppRunMode.release => platform.runActionId,
    },
    platform,
    startMessages: [mode.starting],
    // Process runs continuously until stopped
    command: (projectPath, output) =>
        _buildService(ref)
            .run(projectPath, platform.deviceTarget, output, mode: mode),
    successMessage: mode.succeeded,
    failureMessage: mode.failedWith,
    errorPrefix: RunStrings.runError,
    resetWhenDone: false,
  );

  /// Runs action [id] of [platform] against the loaded project, into the
  /// platform's log; does nothing when no project is loaded. Its errors
  /// feed the AI's Fix Build. See [CommandRunner.run].
  static Future<void> _runProjectAction(
    WidgetRef ref,
    String id,
    FlutterPlatform platform, {
    required List<String> startMessages,
    required Future<int> Function(String projectPath, BuildOutput output)
    command,
    required String successMessage,
    required String Function(int) failureMessage,
    required String errorPrefix,
    bool resetWhenDone = true,
  }) async {
    final projectPath = ref.read(currentProjectPathProvider);
    if (projectPath == null) return;
    // The output shows at once, in the bottom panel
    showBottomView(ref.read, BottomView.output);
    await ref
        .read(commandRunnerProvider.notifier)
        .run(
          id,
          logKey: logKeyOf(platform),
          startMessages: startMessages,
          command: (output) => command(projectPath, output),
          successMessage: successMessage,
          failureMessage: failureMessage,
          errorPrefix: errorPrefix,
          resetWhenDone: resetWhenDone,
          reportsBuildErrors: true,
        );
  }
}
