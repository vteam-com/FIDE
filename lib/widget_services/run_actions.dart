import 'package:fide/models/bottom_view.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/hot_reload.dart';
import 'package:fide/models/run_view.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/debug_readiness_provider.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/panel_actions.dart';
import 'package:fide/providers/run_view_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/widgets/panel_action.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Run & Debug tab's actions on the open project, one set per
/// platform: Clean, each build, Run Release and Run Debug, with the help
/// each shows, their output in the bottom panel, shown as one starts. Their
/// runs belong to [commandRunnerProvider], so they keep going while the
/// tab is hidden; as [TestRuns] are the Test tab's.
abstract final class RunActions {
  /// Id of the action cleaning the project.
  static const String _cleanId = 'clean';

  /// Id of the action running the app in release mode.
  static const String _runId = 'run';

  /// Id of the action running the app in debug mode.
  static const String _debugId = 'debug';

  /// Prefix of each platform's log key.
  static const String _logKeyPrefix = 'execute_';

  /// Every action of the tab, for any platform.
  static final Set<String> ids = {
    _cleanId,
    for (final platform in FlutterPlatform.values)
      for (final build in platform.buildActions) build.id,
    _runId,
    _debugId,
  };

  /// Whether a Run & Debug tab action is busy, ringing the tab.
  static final busyProvider = commandRunnerProvider.select(
    (runs) => runs.isAnyBusy(ids),
  );

  /// Whether the Run Debug action is starting or running an app.
  static final debugRunningProvider = commandRunnerProvider.select(
    (runs) => runs.isRunning(_debugId),
  );

  /// The title bar's Play button: shows the Run & Debug tab on its Launch
  /// view, then runs Run Debug on its platform, as its button there does,
  /// when [debugReadinessProvider] says it can start; the view tells why
  /// it can't otherwise.
  static Future<void> startDebugging(WidgetRef ref) async {
    ref.read(runViewProvider.notifier).select(RunView.launch);
    showLeftPanelTab(ref.read, LeftPanelTab.run);
    final readiness = ref.read(debugReadinessProvider);
    if (readiness == null || !readiness.canStart) return;
    await _runApp(ref, _debugId, readiness.platform, isDebug: true);
  }

  /// The service building, running and cleaning the project.
  static FlutterBuildService _buildService(WidgetRef ref) =>
      ref.read(flutterBuildServiceProvider);

  /// The actions offered for [platform], run through [ref].
  static List<PanelAction> actionsFor(
    WidgetRef ref,
    FlutterPlatform platform,
  ) => [
    PanelAction(
      id: _cleanId,
      icon: Icons.cleaning_services_rounded,
      title: 'Clean',
      description: 'Remove build outputs and generated files',
      details: [
        'Runs flutter clean',
        'Deletes the build/ and .dart_tool/ folders',
        'Removes generated platform files, such as plugin registrants',
        'The next build starts from scratch',
      ],
      onRun: () => _clean(ref, platform),
    ),
    for (final build in platform.buildActions)
      PanelAction(
        id: build.id,
        icon: build.icon,
        title: build.title,
        description: build.description,
        details: build.details,
        onRun: () => _build(ref, build.id, platform, target: build.target),
      ),
    PanelAction(
      id: _runId,
      icon: Icons.rocket_launch_rounded,
      title: 'Run Release',
      description: 'Run application in release mode',
      details: [
        'Runs the Flutter application in release mode',
        'Builds and launches the app',
        'Uses optimized production binaries',
        'Hot reload disabled for performance',
        'Designed for production deployment',
      ],
      onRun: () => _runApp(ref, _runId, platform, isDebug: false),
    ),
    PanelAction(
      id: _debugId,
      icon: Icons.bug_report_rounded,
      title: 'Run Debug',
      description: 'Run application in debug mode with hot reload',
      details: [
        'Runs the Flutter application in debug mode',
        "Each save hot reloads the running app, keeping its state; a change hot reload can't apply restarts it",
        'Hot Reload and Hot Restart under Stop, or in the Run menu, apply the saved code at once',
        'Includes debugging tools and assertions',
      ],
      onRun: () => _runApp(ref, _debugId, platform, isDebug: true),
      liveControls: [
        for (final kind in HotReload.values)
          LiveControl(
            icon: kind.icon,
            tooltip: kind.tooltip,
            status: kind.status,
            onRun: () => ref
                .read(commandRunnerProvider.notifier)
                .reloadApp(_debugId, kind),
          ),
      ],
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
      startMessages: ['Building for $label…'],
      command: (projectPath, output) =>
          _buildService(ref)
              .build(projectPath, platform, output, target: target),
      successMessage: 'Build completed successfully for $label',
      failureMessage: (exitCode) => 'Build failed with exit code $exitCode',
      errorPrefix: 'Build error: ',
    );
  }

  /// Cleans the project. The panel only offers it for platforms the
  /// project has and the host can build.
  static Future<void> _clean(WidgetRef ref, FlutterPlatform platform) =>
      _runProjectAction(
        ref,
        _cleanId,
        platform,
        startMessages: ['Cleaning Flutter project…'],
        // A failed clean throws, so reaching the end means success
        command: (projectPath, output) async {
          await _buildService(ref).clean(projectPath, output);
          return 0;
        },
        successMessage: 'Project cleaned successfully',
        failureMessage: (exitCode) => 'Clean failed with exit code $exitCode',
        errorPrefix: 'Clean error: ',
      );

  /// Key of the log of [platform]'s actions: every platform keeps its own
  /// output.
  static String logKeyOf(FlutterPlatform platform) =>
      '$_logKeyPrefix${platform.name}';

  /// Runs the app on [platform] in debug or release mode as action [id].
  static Future<void> _runApp(
    WidgetRef ref,
    String id,
    FlutterPlatform platform, {
    required bool isDebug,
  }) => _runProjectAction(
    ref,
    id,
    platform,
    startMessages: ['${isDebug ? 'Debugging' : 'Running'} Flutter app…'],
    // Process runs continuously until stopped
    command: (projectPath, output) =>
        _buildService(ref)
            .run(projectPath, platform.deviceTarget, output, isDebug: isDebug),
    successMessage: 'App ${isDebug ? 'debugged' : 'ran'} successfully',
    failureMessage: (exitCode) =>
        'App ${isDebug ? 'debug' : 'run'} failed with exit code $exitCode',
    errorPrefix: 'Run error: ',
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
