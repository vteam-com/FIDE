import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/sdk_floor.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/pubspec_upgrader.dart';

part 'project_maintenance_service.maintenance_exception.dart';
part 'project_maintenance_service.version_conflict_exception.dart';

/// Dependency chores for a Flutter project: `pub outdated` and upgrading
/// pubspec constraints, all of them or the packages the user picks.
///
/// Chores that can't finish throw a [MaintenanceException]; an upgrade pub
/// can't resolve throws its [VersionConflictException].
class ProjectMaintenanceService {
  final ProcessRunner _runner;

  final ProjectConfigReader _config;

  /// Creates a maintenance service that launches commands through
  /// [_runner] and reads and rewrites pubspec.yaml with [config].
  const ProjectMaintenanceService(this._runner, {required this._config});

  /// What `flutter pub outdated --json --show-all` reports for the
  /// project at [projectPath]: every package, up to date or not.
  ///
  /// Throws a [MaintenanceException] on command or parse failure.
  Future<PubOutdated> outdated(String projectPath) async {
    final result = await _runner.runChecked(
      FlutterSdk.executable,
      [DataKeys.pub, DataKeys.outdated, '--json', '--show-all'],
      workingDirectory: projectPath,
      error: (result) =>
          MaintenanceException('Failed to check outdated: ${result.stderr}'),
    );
    try {
      return PubOutdated.parse(result.stdout.toString());
    } on FormatException catch (e) {
      throw MaintenanceException(
        'Invalid JSON response from flutter pub outdated: ${e.message}',
      );
    }
  }

  /// Raises direct and dev dependency constraints in pubspec.yaml to their
  /// latest resolvable versions, then runs `flutter pub get`, as
  /// [upgrade] does.
  Future<List<PubOutdatedPackage>> upgradeToResolvable(
    String projectPath,
  ) async {
    final report = await outdated(projectPath);
    return upgrade(projectPath, report.upgradable);
  }

  /// Raises the constraints of [packages] in pubspec.yaml to their
  /// resolvable versions, then runs `flutter pub get`; pubspec.yaml is
  /// put back as it was when pub fails, so a failed upgrade changes
  /// nothing.
  ///
  /// Returns the packages raised; empty when everything was already
  /// current. Throws a [MaintenanceException] on command failure, a
  /// [VersionConflictException] when pub can't resolve the result.
  Future<List<PubOutdatedPackage>> upgrade(
    String projectPath,
    Iterable<PubOutdatedPackage> packages,
  ) async {
    var upgraded = const <PubOutdatedPackage>[];
    await _editThenGet(projectPath, (yaml) {
      final upgrade = PubspecUpgrader.upgrade(yaml, packages);
      upgraded = upgrade.upgraded;
      return upgrade.yaml;
    });
    return upgraded;
  }

  /// Raises the Dart and Flutter SDK constraints of the app at
  /// [projectPath] to the oldest SDKs its locked packages accept, as
  /// pubspec.lock tells ([SdkFloor]), then runs `flutter pub get`;
  /// pubspec.yaml is put back as it was when pub fails.
  ///
  /// Returns the constraints raised; empty when none was below. Throws as
  /// [upgrade] does.
  Future<List<SdkGap>> raiseSdkConstraints(String projectPath) async {
    final lock = await _config.readIfExists(
      ProjectPaths(projectPath).pubspecLock,
    );
    var raised = const <SdkGap>[];
    await _editThenGet(projectPath, (yaml) {
      raised = SdkFloor.of(yaml, lock).gaps;
      return SdkFloor.raise(yaml, raised);
    });
    return raised;
  }

  /// Removes the dependencies [names] from the pubspec.yaml of the project
  /// at [projectPath], direct and dev ones alike, then runs `flutter pub
  /// get`; pubspec.yaml is put back as it was when pub fails.
  ///
  /// Returns the names removed, those pubspec.yaml declared. Throws as
  /// [upgrade] does.
  Future<List<String>> removeDependencies(
    String projectPath,
    Iterable<String> names,
  ) async {
    var removed = const <String>[];
    await _editThenGet(projectPath, (yaml) {
      final removal = PubspecUpgrader.remove(yaml, names);
      removed = removal.removed;
      return removal.yaml;
    });
    return removed;
  }

  /// Rewrites the pubspec.yaml of the project at [projectPath] with
  /// [edit], then runs `flutter pub get`, putting pubspec.yaml back as it
  /// was when pub fails, so a failed change changes nothing; [edit]
  /// changing nothing runs nothing.
  ///
  /// Throws a [MaintenanceException] when pubspec.yaml is missing or the
  /// command fails, a [VersionConflictException] when pub can't resolve.
  Future<void> _editThenGet(
    String projectPath,
    String Function(String yaml) edit,
  ) async {
    String? original;
    var changed = false;
    final found = await _config.updatePubspec(projectPath, (yaml) {
      original = yaml;
      final edited = edit(yaml);
      changed = edited != yaml;
      return edited;
    });
    if (!found) throw const MaintenanceException('pubspec.yaml not found');
    if (!changed) return;

    try {
      await _runChecked(FlutterSdk.executable, [
        DataKeys.pub,
        'get',
      ], workingDirectory: projectPath);
    } on MaintenanceException {
      if (original case final original?) {
        await _config.updatePubspec(projectPath, (_) => original);
      }
      rethrow;
    }
  }

  /// Runs a command to completion.
  ///
  /// Throws a [VersionConflictException] when it fails on pub's version
  /// solving, else a [MaintenanceException] with its exit code and stderr.
  Future<void> _runChecked(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
  }) async {
    await _runner.runChecked(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      runInShell: true,
      error: (result) {
        final error = '${result.stderr}';
        return VersionConflictException.isConflict(error)
            ? VersionConflictException.fromPubError(error)
            : MaintenanceException(
                'Command failed with exit code ${result.exitCode}\n$error',
              );
      },
    );
  }
}
