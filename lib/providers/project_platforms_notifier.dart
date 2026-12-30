import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/platform_removal.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/providers/action_guard.dart';
import 'package:fide/providers/build_service_providers.dart';
import 'package:fide/providers/command_runner.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/services/agent_reports.dart';
import 'package:fide/services/chat_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// The platforms the open project has a folder for, empty without a
/// project; read again as its tree changes, such as by a `flutter create`
/// in the terminal or a Git checkout.
final projectPlatformsProvider =
    NotifierProvider<ProjectPlatformsNotifier, Set<FlutterPlatform>>(
      ProjectPlatformsNotifier.new,
    );

/// Whether an action works on a platform's app, building it, running it or
/// cleaning the project, so its files are in use.
final platformInUseProvider = Provider.family<bool, FlutterPlatform>(
  (ref, platform) => ref.watch(
    commandRunnerProvider.select(
      (runs) => runs.isAnyRunning(platform.workingActionIds),
    ),
  ),
);

/// Tells the open project's platforms, adds one and removes one, for the
/// Run & Debug tab and the AI agent alike.
class ProjectPlatformsNotifier extends Notifier<Set<FlutterPlatform>> {
  @override
  Set<FlutterPlatform> build() {
    ref.watch(projectTreeRevisionProvider);
    final projectPath = ref.watch(currentProjectPathProvider);
    return projectPath == null
        ? const {}
        : ref.watch(projectConfigReaderProvider).platforms(projectPath);
  }

  @override
  bool updateShouldNotify(
    Set<FlutterPlatform> previous,
    Set<FlutterPlatform> next,
  ) => !setEquals(previous, next);

  /// Adds [platform] to the open project, each step told to [onStep], and
  /// tells how it went; [cancel] stops it before it changes the project.
  Future<ActionOutcome> add(
    FlutterPlatform platform, {
    AiCancelToken? cancel,
    void Function(String step)? onStep,
  }) => ActionGuard.run(
    AppStrings.actionOn(AppStrings.addVerb, platform.displayName),
    () async {
      final projectPath = _projectPath;
      final identifier = await ref
          .read(platformEditorProvider)
          .add(projectPath, platform, cancel: cancel, onStep: onStep);
      await _changed(projectPath, platform);
      return ActionOutcome.success(
        RunStrings.platformAdded(platform.displayName, identifier),
      );
    },
  );

  /// What removing [platform] from the open project would lose for good.
  Future<PlatformRemoval> removalOf(FlutterPlatform platform) =>
      ref.read(platformEditorProvider).removalOf(_projectPath, platform);

  /// Removes [platform] from the open project, whatever [removalOf] says
  /// it loses, and tells how it went; refused while its files are in use
  /// ([platformInUseProvider]).
  Future<ActionOutcome> remove(FlutterPlatform platform) => ActionGuard.run(
    AppStrings.actionOn(AppStrings.removeVerb, platform.displayName),
    () async {
      final projectPath = _projectPath;
      if (ref.read(platformInUseProvider(platform))) {
        throw StateError(RunStrings.platformIsBusy);
      }
      await ref.read(platformEditorProvider).remove(projectPath, platform);
      await _changed(projectPath, platform);
      return ActionOutcome.success(
        RunStrings.platformRemoved(platform.displayName),
      );
    },
  );

  /// [add]s [platform] for the AI agent; completes with how it went for
  /// the model, a failure thrown as a [StateError].
  Future<String> addForAgent(FlutterPlatform platform, AiCancelToken cancel) =>
      _toldToAgent(add(platform, cancel: cancel));

  /// [remove]s [platform] for the AI agent, but only when Git brings back
  /// all of it, as nobody is asked first; completes as [addForAgent] does.
  Future<String> removeForAgent(FlutterPlatform platform) async {
    final removal = await removalOf(platform);
    if (!removal.isUndoable) {
      throw StateError(
        AiStrings.platformKept(
          platform.displayName,
          removal.isInGit
              ? RunStrings.gitLacksFiles(
                  AgentReports.listed(
                    removal.lost,
                    AppMetric.lostFilesListed,
                  ).join('\n'),
                )
              : RunStrings.nothingBringsItBack,
        ),
      );
    }
    return _toldToAgent(remove(platform));
  }

  /// What the agent tells the model of [change]'s outcome.
  ///
  /// Throws a [StateError] when it failed, so no reply claims a change.
  static Future<String> _toldToAgent(Future<ActionOutcome> change) async {
    final outcome = await change;
    if (!outcome.succeeded) throw StateError(outcome.message);
    return AiStrings.platformChanged(outcome.message);
  }

  /// The open project's root.
  ///
  /// Throws a [StateError] without one.
  String get _projectPath =>
      ref.read(currentProjectPathProvider) ??
      (throw StateError(AppStrings.noProjectIsOpen));

  /// Reads the platforms again once [platform] of the project at
  /// [projectPath] changed, closes the tabs of its files that are gone,
  /// and has the analyses reading the project's settings run again.
  Future<void> _changed(String projectPath, FlutterPlatform platform) async {
    ref.invalidateSelf();
    final paths = ProjectPaths(projectPath);
    final folder = paths.platformDir(platform);
    await ref.read(openDocumentsProvider.notifier).reloadWritten([
      paths.metadata,
      for (final document in ref.read(openDocumentsProvider).documents)
        if (p.isWithin(folder, document.filePath)) document.filePath,
    ]);
  }
}
