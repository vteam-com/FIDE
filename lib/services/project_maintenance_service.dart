import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/lint_setup.dart';
import 'package:fide/models/package_holds.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/models/sdk_floor.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/pubspec_upgrader.dart';
import 'package:path/path.dart' as p;

part 'project_maintenance_service.maintenance_exception.dart';
part 'project_maintenance_service.version_conflict_exception.dart';

/// Dependency chores for a Flutter project: `pub outdated`, upgrading
/// pubspec constraints, all of them or the packages the user picks,
/// overriding one past what holds it back, and turning on the recommended
/// lint rules.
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
      error: (result) => MaintenanceException(
        AppStrings.failed(
          PackageStrings.checkOutdated,
          '${result.stderr}'.trim(),
        ),
      ),
    );
    try {
      return PubOutdated.parse(result.stdout.toString());
    } on FormatException catch (e) {
      throw MaintenanceException(
        PackageStrings.invalidJsonResponseFromFlutterPub(e.message),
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

  /// The file whose `dependency_overrides` pub reads for the project at
  /// [projectPath], where [overrideVersions] writes: its
  /// `pubspec_overrides.yaml` when that declares some, as pub then
  /// ignores the pubspec's, else pubspec.yaml.
  Future<String> overridesFile(String projectPath) async {
    final yaml = await _config.readIfExists(
      ProjectPaths(projectPath).pubspecOverrides,
    );
    return PackageHolds.overridesFileOf(
      yaml == null ? null : Pubspec.parse(yaml),
    );
  }

  /// Forces each package of [versions] to its version in the
  /// `dependency_overrides` pub reads ([overridesFile]), whatever the
  /// other packages accept, then runs `flutter pub get`; the file is put
  /// back as it was when pub fails, so a failed override changes nothing.
  /// Throws as [upgrade] does.
  Future<void> overrideVersions(
    String projectPath,
    Map<String, String> versions,
  ) async => _editThenGet(
    projectPath,
    (yaml) => PubspecUpgrader.withOverrides(yaml, versions),
    file: await overridesFile(projectPath),
  );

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

  /// Turns on the recommended lint rules ([LintSetup]) of the project at
  /// [projectPath] when its `analysis_options.yaml` turns on none: adds
  /// their package as a dev dependency with `flutter pub add`, which
  /// changes nothing when pub fails, unless pubspec.yaml declares it, then
  /// includes its rules in `analysis_options.yaml`, writing the file when
  /// there is none.
  ///
  /// Returns the package whose rules were included; null when the project
  /// lints already. Throws as [upgrade] does.
  Future<String?> addLintRules(String projectPath) async {
    final pubspec = await _config.pubspec(projectPath);
    if (pubspec == null) {
      throw const MaintenanceException(PackageStrings.pubspecYamlNotFound);
    }
    final path = ProjectPaths(projectPath).analysisOptions;
    final options = await _config.readIfExists(path);
    final setup = LintSetup.of(pubspec, options);
    if (setup.hasRules) return null;
    if (!setup.isDeclaredIn(pubspec)) {
      await _runChecked(FlutterSdk.executable, [
        DataKeys.pub,
        DataKeys.add,
        _devFlag,
        setup.package,
      ], workingDirectory: projectPath);
    }
    await File(path).writeAsString(setup.withInclude(options));
    return setup.package;
  }

  /// Adds or pins the packages [names] of the project at [projectPath],
  /// as `pub add` names them (`dev:lints` for a dev dependency), each to
  /// the version it resolves, then gets the dependencies; a package
  /// already declared, such as with `any`, gets the resolved version's
  /// caret constraint. Throws as [upgrade] does.
  Future<void> addDependencies(String projectPath, List<String> names) =>
      _runChecked(FlutterSdk.executable, [
        DataKeys.pub,
        DataKeys.add,
        ...names,
      ], workingDirectory: projectPath);

  /// Gets the dependencies of the project at [projectPath] as its
  /// pubspec.yaml declares them, such as once it was put back. Throws as
  /// [upgrade] does.
  Future<void> getDependencies(String projectPath) => _runChecked(
    FlutterSdk.executable,
    [DataKeys.pub, DataKeys.get],
    workingDirectory: projectPath,
  );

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

  /// Rewrites the [file] of the project at [projectPath], its
  /// pubspec.yaml unless given, with [edit], then runs `flutter pub get`,
  /// putting the file back as it was when pub fails, so a failed change
  /// changes nothing; [edit] changing nothing runs nothing.
  ///
  /// Throws a [MaintenanceException] when the file is missing or the
  /// command fails, a [VersionConflictException] when pub can't resolve.
  Future<void> _editThenGet(
    String projectPath,
    String Function(String yaml) edit, {
    String file = Pubspec.fileName,
  }) async {
    final path = p.join(projectPath, file);
    String? original;
    var changed = false;
    final found = await _config.updateFile(path, (yaml) {
      original = yaml;
      final edited = edit(yaml);
      changed = edited != yaml;
      return edited;
    });
    if (!found) {
      throw const MaintenanceException(PackageStrings.pubspecYamlNotFound);
    }
    if (!changed) return;

    try {
      await _runChecked(FlutterSdk.executable, [
        DataKeys.pub,
        DataKeys.get,
      ], workingDirectory: projectPath);
    } on MaintenanceException {
      if (original case final original?) {
        await _config.updateFile(path, (_) => original);
      }
      rethrow;
    }
  }

  /// The flag of `pub add` adding a dev dependency.
  static const String _devFlag = '--dev';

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
                PackageStrings.commandFailedWithExitCodeExitCode(
                  result.exitCode,
                  error,
                ),
              );
      },
    );
  }
}
