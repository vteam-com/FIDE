/// The providers of the services FIDE reaches its host through: processes,
/// files, the network, the platform's dialogs and FIDE's own install.
library;

import 'dart:io';

import 'package:fide/models/flutter_platform.dart';
import 'package:fide/services/app_quit.dart';
import 'package:fide/services/app_updater.dart';
import 'package:fide/services/audio_file_service.dart';
import 'package:fide/services/desktop_shell.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:fide/services/login_shell_environment.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/system_memory.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// Asks the user for a folder; null when they cancel.
typedef FolderPicker = Future<String?> Function();

/// Finds the user's documents directory.
typedef DocumentsDirectoryFinder = Future<Directory> Function();

/// Provides the [LoginShellEnvironment] the app shares, so the login
/// shell is read once per run: every launched process gets the variables
/// its [LoginShellEnvironment.load] reads.
final loginShellEnvironmentProvider = Provider<LoginShellEnvironment>(
  (_) => LoginShellEnvironment(),
);

/// Provides the [ProcessRunner] every service uses to launch commands, in
/// the login shell's environment; override in tests to fake external
/// tools.
final processRunnerProvider = Provider<ProcessRunner>(
  (ref) => ProcessRunner.withEnvironment(
    ref.watch(loginShellEnvironmentProvider).load,
  ),
);

/// Provides the [ProjectFileWalker] services list a project's files with.
final projectFileWalkerProvider = Provider<ProjectFileWalker>(
  (_) => const ProjectFileWalker(),
);

/// The operating system FIDE runs on, as [Platform.operatingSystem]
/// names it; override in tests to drive another platform's behaviour.
final hostOperatingSystemProvider = Provider<String>(
  (_) => Platform.operatingSystem,
);

/// The computer's memory in GB, read once ([SystemMemory.gigabytes]),
/// without blocking the UI; null when it can't be read. Override in tests
/// to pick the default local model.
final systemMemoryGbProvider = FutureProvider<int?>(
  (_) => SystemMemory.gigabytes(),
);

/// Provides the [DesktopShell] of the platform FIDE runs on, chosen once.
final desktopShellProvider = Provider<DesktopShell>(
  (ref) => DesktopShell.forOperatingSystem(
    ref.watch(hostOperatingSystemProvider),
    ref.watch(processRunnerProvider),
  ),
);

/// Provides the [ProjectConfigReader] services read a project's pubspec,
/// `l10n.yaml` and platform folders with.
final projectConfigReaderProvider = Provider<ProjectConfigReader>(
  (_) => const ProjectConfigReader(),
);

/// The desktop platform FIDE runs on, which decides what it can build;
/// null on an OS Flutter does not target.
final hostPlatformProvider = Provider<FlutterPlatform?>(
  (ref) => FlutterPlatform.fromId(ref.watch(hostOperatingSystemProvider)),
);

/// Provides the HTTP client network services send requests through;
/// override in tests with a `MockClient`.
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// Provides the [AppUpdater] keeping FIDE up to date; null in a debug or
/// profile build, as when FIDE runs from its source code, which Git
/// updates.
final appUpdaterProvider = Provider<AppUpdater?>(
  (ref) => kReleaseMode
      ? AppUpdater.forOperatingSystem(
          ref.watch(hostOperatingSystemProvider),
          ref.watch(httpClientProvider),
          ref.watch(processRunnerProvider),
          executable: Platform.resolvedExecutable,
          processId: pid,
        )
      : null,
);

/// Quits FIDE, as [quitApp] does; override in tests, which can't exit.
final quitAppProvider = Provider<Future<void> Function()>((_) => quitApp);

/// FIDE's version, such as `1.2.0`, as its build names it.
final appVersionProvider = FutureProvider<String>(
  (_) async => (await PackageInfo.fromPlatform()).version,
);

/// Provides the [AudioFileService] the audio editor loads and saves sounds
/// with.
final audioFileServiceProvider = Provider<AudioFileService>(
  (ref) => AudioFileService(ref.watch(processRunnerProvider)),
);

/// Provides the [FileContentReader] that loads files as text for the
/// editor and the outline.
final fileContentReaderProvider = Provider<FileContentReader>(
  (_) => const FileContentReader(),
);

/// Provides the [FileEntryService] the tree panels create, rename and delete
/// entries with.
final fileEntryServiceProvider = Provider<FileEntryService>(
  (_) => const FileEntryService(),
);

/// Parent directory the new-project wizard starts in; null means the user's
/// documents directory.
final newProjectParentDirectoryProvider = Provider<String?>((_) => null);

/// Provides the [FolderPicker] the Open Project actions ask for a folder
/// with; override in tests to answer without a dialog.
final folderPickerProvider = Provider<FolderPicker>((_) => _pickFolderPath);

/// Shows the platform's folder picker and returns the chosen folder's path;
/// null when the user cancels. On desktop the picker answers with a `file`
/// URI, whose path FIDE works with.
Future<String?> _pickFolderPath() async =>
    (await FilePicker.pickDirectory())?.toFilePath();

/// Provides the [DocumentsDirectoryFinder] the new-project wizard starts
/// in without a configured parent; override in tests to skip the platform.
final documentsDirectoryProvider = Provider<DocumentsDirectoryFinder>(
  (_) => getApplicationDocumentsDirectory,
);
