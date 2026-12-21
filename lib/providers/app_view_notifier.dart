import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/app_view_state.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the window shows below the title bar; see [AppViewNotifier].
final appViewProvider = NotifierProvider<AppViewNotifier, AppViewState>(
  AppViewNotifier.new,
);

/// Why the last project the user asked for did not open, waiting to be
/// shown; the app clears it once shown.
final projectOpenErrorProvider = settableProvider<String?>((_ /*ref*/) => null);

/// Moves the app between its views: opening a project shows the IDE or,
/// when it fails, the welcome screen; closing it returns to the welcome
/// screen. [ProjectManager] does the loading.
class AppViewNotifier extends Notifier<AppViewState> {
  /// What opening a project does, as a failure words it.
  static const String _loadProject = AppStrings.loadTheProject;

  /// Message shown when a picked folder is no Flutter project.
  static String get invalidProjectMessage =>
      AppStrings.failed(_loadProject, AppStrings.notAFlutterProject);

  @override
  AppViewState build() {
    // Closing the project, from any menu, leaves the IDE
    ref.listen(openProjectLoaded, (_, loaded) {
      final loading = ref.read(projectLoadingProvider);
      if (!loaded && !loading && state == AppViewState.mainLayout) {
        state = AppViewState.welcome;
      }
    });
    return ref.read(projectLoadedProvider)
        ? AppViewState.mainLayout
        : AppViewState.welcome;
  }

  /// Closes the open project and its documents.
  void closeProject() => ref.read(projectManagerProvider).unloadProject();

  /// Shows the IDE, whose panels show their own loading, and loads the
  /// project at [directoryPath] into it; when it fails, shows the welcome
  /// screen. Returns whether it opened.
  Future<bool> loadProject(String directoryPath) async {
    state = AppViewState.mainLayout;
    final opened = await ref
        .read(projectManagerProvider)
        .loadProject(directoryPath);
    if (ref.mounted && !opened) state = AppViewState.welcome;
    return opened;
  }

  /// Reopens the most recent project, if there is one.
  Future<void> openRecentProject() async {
    final recent = ref.read(mruFoldersProvider);
    if (recent.isNotEmpty) await loadProject(recent.first);
  }

  /// Asks for a folder and loads it as a project; a folder that does not
  /// open sets [projectOpenErrorProvider].
  Future<void> pickAndOpenProject() async {
    try {
      final folder = await ref.read(folderPickerProvider)();
      if (folder == null || await loadProject(folder)) return;
      _reportOpenError(invalidProjectMessage);
    } on Exception catch (e) {
      _reportOpenError(ReadableError.failed(_loadProject, e));
    }
  }

  /// Closes the open project and starts the new-project wizard.
  void showCreateProject() {
    closeProject();
    state = AppViewState.createProject;
  }

  /// Leaves the new-project wizard for the welcome screen.
  void showWelcome() => state = AppViewState.welcome;

  /// Hands [message] to the app to show, when the notifier is still alive.
  void _reportOpenError(String message) {
    if (ref.mounted) {
      ref.read(projectOpenErrorProvider.notifier).set(message);
    }
  }
}
