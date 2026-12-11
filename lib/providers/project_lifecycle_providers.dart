import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/loading_action.dart';
import 'package:fide/models/open_project.dart';
import 'package:fide/models/project_node.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/loading_progress.dart';
import 'package:fide/services/project_service.dart';
import 'package:fide/services/project_state_sink.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:logging/logging.dart';

export 'package:fide/models/loading_action.dart';

/// The file selected in the Explorer and shown in the editor, or null.
final selectedFileProvider = settableProvider<FileSystemItem?>((_) => null);

/// The project open in the window, or null without one: its path and its
/// tree, written at once.
final openProjectProvider = NotifierProvider<OpenProjectNotifier, OpenProject?>(
  OpenProjectNotifier.new,
);

/// Holds the [OpenProject], replaced whole when a project opens or closes.
class OpenProjectNotifier extends Notifier<OpenProject?> {
  @override
  OpenProject? build() => null;

  /// Makes [project] the open one; null closes the open project.
  void open(OpenProject? project) => state = project;
}

/// Whether a project is open, as [openProjectProvider] tells it at once:
/// a listener that must act before anything else sees the switch, such
/// as one stopping the old project's work, listens here, as the derived
/// providers below notify their listeners a moment later.
final ProviderListenable<bool> openProjectLoaded = openProjectProvider.select(
  (open) => open != null,
);

/// Root folder of the open project, as [openProjectProvider] tells it at
/// once (see [openProjectLoaded]).
final ProviderListenable<String?> openProjectPath = openProjectProvider.select(
  (open) => open?.path,
);

/// Whether a project is open, derived from [openProjectProvider].
final projectLoadedProvider = Provider<bool>(
  (ref) => ref.watch(openProjectLoaded),
);

/// Root folder of the open project, or null without one, derived from
/// [openProjectProvider].
final currentProjectPathProvider = Provider<String?>(
  (ref) => ref.watch(openProjectPath),
);

/// File tree of the open project, or null without one, derived from
/// [openProjectProvider].
final currentProjectRootProvider = Provider<ProjectNode?>(
  (ref) => ref.watch(openProjectProvider.select((open) => open?.root)),
);

/// Bumped each time the current project tree changes in place (file
/// system events, folders read), so tree views rebuild even though the root
/// object is the same.
final projectTreeRevisionProvider = settableProvider<int>((_) => 0);

/// Root folder of the project loading, or null while none is: the panels
/// waiting on it name it.
final loadingProjectPathProvider = settableProvider<String?>((_) => null);

/// Whether a project is loading, for the panels waiting on it.
final projectLoadingProvider = Provider<bool>(
  (ref) => ref.watch(loadingProjectPathProvider) != null,
);

/// Provides the [ProjectService] doing `ProjectManager`'s loading steps;
/// it stops watching the project when the provider is disposed.
final projectServiceProvider = Provider<ProjectService>((ref) {
  final service = ProjectService(
    _ProviderProjectStateSink(ref),
    ref.read(fileSystemWatcherProvider),
    ref.read(projectConfigReaderProvider),
    loadTree: ref.read(projectTreeLoaderProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

/// Reports the steps of loading a project to the log, each as it ends: the
/// panels show the load as a spinner and no screen lists its steps, so
/// they stay out of [loadingActionsProvider], New Flutter Project's.
final projectLoadProgressProvider = Provider<LoadingProgress>(
  (_ /*ref*/) => LoadingProgress(_logEndedStep),
);

/// Logs the last step of [actions] once it has ended.
void _logEndedStep(List<LoadingAction> actions) {
  final last = actions.isEmpty ? null : actions.last;
  if (last == null || last.status == LoadingStatus.pending) return;
  _loadLogger.fine('${last.step}. ${last.text}: ${last.status.name}');
}

/// The log of the project loads' steps.
final Logger _loadLogger = Logger('ProjectLoad');

/// Why the last project creation failed, waiting to be shown; the app
/// clears it once shown.
final projectCreationErrorProvider = settableProvider<String?>(
  (_ /*ref*/) => null,
);

/// The steps of the project New Flutter Project is creating, listed on
/// its last step; a project load never writes here.
final loadingActionsProvider = settableProvider<List<LoadingAction>>(
  (_ /*ref*/) => [],
);

/// Publishes the project state [ProjectService] reports to the providers
/// above.
class _ProviderProjectStateSink implements ProjectStateSink {
  final Ref _ref;

  _ProviderProjectStateSink(this._ref);

  @override
  void bumpProjectTreeRevision() {
    _ref.read(projectTreeRevisionProvider.notifier).bump();
  }

  @override
  void clearSelectedFile() {
    _ref.read(selectedFileProvider.notifier).set(null);
  }

  @override
  void setOpenProject(OpenProject? project) {
    _ref.read(openProjectProvider.notifier).open(project);
  }
}
