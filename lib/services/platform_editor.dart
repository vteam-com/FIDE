import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/flutter_metadata.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/platform_removal.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/app_identifier_reader.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:fide/services/flutter_create.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

/// Adds a platform to a Flutter app, or removes one: its folder, and what
/// `.metadata` says of it.
///
/// A platform added is created in a folder apart, which alone moves into
/// the project: run on the project itself, `flutter create` also writes
/// again the files its author deleted, such as the counter app's
/// `test/widget_test.dart`, which compiles in no other app, and refuses
/// a project whose apps have identifiers of different organizations.
class PlatformEditor {
  /// Creates an editor making platforms with [_create], asking [_git] what
  /// a removal loses, naming the new app after those [identifiers] reads,
  /// reading and writing the project's settings with [config], moving and
  /// deleting folders with [entries], and getting the packages with
  /// [maintenance].
  const PlatformEditor(
    this._create,
    this._git, {
    required this._identifiers,
    required this._config,
    required this._entries,
    required this._maintenance,
  });

  static final Logger _logger = Logger('PlatformEditor');

  /// What the name of the folder a platform is created in starts with.
  static const String _stagingPrefix = 'fide_platform_';

  final FlutterCreate _create;
  final GitRunner _git;
  final AppIdentifierReader _identifiers;
  final ProjectConfigReader _config;
  final FileEntryService _entries;
  final ProjectMaintenanceService _maintenance;

  /// Adds [platform] to the project at [projectPath], as `flutter create`
  /// writes it for an app named as the project and of its organization,
  /// then gets the packages, so its plugins are registered; each step told
  /// to [onStep]. Returns the new app's identifier, null for a platform
  /// without one.
  ///
  /// Throws a [StateError] saying why when the project is no app or has
  /// the platform already, an [Exception] when Flutter can't create it,
  /// and an [AiCancelledException] once [cancel]led, the project then as
  /// it was.
  Future<String?> add(
    String projectPath,
    FlutterPlatform platform, {
    AiCancelToken? cancel,
    void Function(String step)? onStep,
  }) async {
    final paths = ProjectPaths(projectPath);
    final folder = paths.platformDir(platform);
    if (_entries.exists(folder)) {
      throw StateError(RunStrings.platformAlreadyThere(platform.displayName));
    }
    await _requireApp(projectPath);
    final name = await _config.requirePackageName(projectPath);
    // On the project's own disk, so what is created moves in at once
    final staging = await _entries.createTempFolder(
      _stagingPrefix,
      within: p.join(projectPath, ProjectPaths.dartToolFolder),
    );
    onStep?.call(RunStrings.creatingPlatform(platform.displayName));
    try {
      final app = ProjectPaths(p.join(staging, name));
      await _create.run(
        app.root,
        name: name,
        platforms: [platform],
        organization: await _identifiers.organizationFor(projectPath, platform),
        getsPackages: false,
      );
      final created = app.platformDir(platform);
      // Flutter makes the rest of the app without a word
      if (!_entries.folderExists(created)) {
        throw StateError(
          RunStrings.platformIsOffInFlutter(
            platform.displayName,
            platform.enableCommand,
          ),
        );
      }
      cancel?.throwIfCancelled();
      await _entries.rename(created, folder, isDirectory: true);
      final metadata = await _config.readIfExists(app.metadata) ?? '';
      await _config.updateFile(
        paths.metadata,
        (yaml) =>
            FlutterMetadata.withPlatform(yaml, platform, created: metadata),
      );
    } finally {
      await _entries.delete(staging, isDirectory: true);
    }
    onStep?.call(RunStrings.gettingPackages);
    try {
      await _maintenance.getDependencies(projectPath);
    } on MaintenanceException catch (error) {
      // pub may be offline; the platform's first build gets them
      _logger.info('Packages left to the next build', error);
    }
    return _identifiers.identifierOf(projectPath, platform);
  }

  /// What removing [platform] from the project at [projectPath] would lose
  /// for good.
  Future<PlatformRemoval> removalOf(
    String projectPath,
    FlutterPlatform platform,
  ) async => PlatformRemoval.of(
    platform,
    await _git.uncopiedFiles(ProjectPaths(projectPath).platformDir(platform)),
  );

  /// Removes [platform] from the project at [projectPath], whatever its
  /// folder holds: [removalOf] tells what is lost.
  ///
  /// Throws a [StateError] saying why when the project is no app or lacks
  /// the platform.
  Future<void> remove(String projectPath, FlutterPlatform platform) async {
    final paths = ProjectPaths(projectPath);
    final folder = paths.platformDir(platform);
    if (!_entries.folderExists(folder)) {
      throw StateError(RunStrings.debugPlatformMissing(platform.displayName));
    }
    await _requireApp(projectPath);
    await _entries.delete(folder, isDirectory: true);
    await _config.updateFile(
      paths.metadata,
      (yaml) => FlutterMetadata.withoutPlatform(yaml, platform),
    );
  }

  /// Throws a [StateError] when the project at [projectPath] is a plugin,
  /// a package or a module, whose platform folders are no app's.
  Future<void> _requireApp(String projectPath) async {
    final metadata = await _config.readIfExists(
      ProjectPaths(projectPath).metadata,
    );
    if (metadata != null && FlutterMetadata.isNoApp(metadata)) {
      throw StateError(RunStrings.platformsAreForApps);
    }
  }
}
