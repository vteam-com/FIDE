import 'dart:isolate';

import 'package:fide/models/dart_package_config.dart';
import 'package:fide/models/package_manifest.dart';
import 'package:fide/models/package_resolution.dart';
import 'package:fide/models/pub_listing.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/models/yaml_map.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/pub_dev.dart';
import 'package:path/path.dart' as p;

/// Reads what a project's resolution tells ([PackageResolution]),
/// offline: the pubspec of each package pub resolved, found through the
/// package config, the pubspec of each release a package may move to,
/// from the version listings pub keeps in its cache, which `flutter pub
/// outdated` refreshes, and the SDKs installed, from the Flutter SDK's
/// version file. Nothing leaves the computer.
class PackageResolutionReader {
  /// Creates the reader of the pub cache at [pubCache].
  const PackageResolutionReader({this._pubCache});

  /// The pub cache folder; null when it can't be found.
  final String? _pubCache;

  /// What [report] tells of the project at [projectPath], read in a
  /// background isolate, as it reads the pubspec of every package
  /// resolved.
  Future<PackageResolution> read(String projectPath, PubOutdated report) {
    final pubCache = _pubCache;
    return Isolate.run(() => readSync(projectPath, report, pubCache: pubCache));
  }

  /// [read] on the calling isolate, the listings read from the pub cache
  /// at [pubCache].
  static PackageResolution readSync(
    String projectPath,
    PubOutdated report, {
    String? pubCache,
  }) {
    final pubspec =
        ProjectConfigReader.pubspecIn(projectPath) ?? Pubspec.parse('');
    final overrides = ProjectConfigReader.pubspecOverridesIn(projectPath);
    if (report.latestHeldBack.isEmpty && report.upgradable.isEmpty) {
      return PackageResolution.of(
        report,
        pubspec: pubspec,
        pubspecOverrides: overrides,
      );
    }
    final config = ProjectConfigReader.packageConfigIn(projectPath);
    final listings = <String, Map<String, dynamic>?>{};
    return PackageResolution.of(
      report,
      pubspec: pubspec,
      pubspecOverrides: overrides,
      locked: _locked(config, project: pubspec.name),
      release: (name, version) {
        final listing = listings.putIfAbsent(
          name,
          () => PubDev.readListingIn(pubCache, name),
        );
        return PubListing.manifestOf(listing, version);
      },
      sdks: _sdks(config?.flutterRoot),
    );
  }

  /// The manifest of each package [config] lists, but the [project]'s
  /// own, by name; empty before `pub get` wrote it.
  static Map<String, PackageManifest> _locked(
    DartPackageConfig? config, {
    String? project,
  }) {
    if (config == null) return const {};
    return {
      for (final MapEntry(key: name, value: root) in config.roots.entries)
        if (name != project)
          if (_yamlAt(p.join(root, Pubspec.fileName)) case final pubspec?)
            name: PackageManifest.of(
              pubspec,
              isSdk: config.isSdkPackage(name),
            ),
    };
  }

  /// The versions of the SDKs installed with the Flutter SDK at
  /// [flutterRoot], by `environment:` key; empty when unknown.
  static Map<String, String> _sdks(String? flutterRoot) {
    if (flutterRoot == null) return const {};
    final (:flutter, :dart) = FlutterSdk.installedVersionsIn(flutterRoot);
    return {Pubspec.sdkKey: ?dart, Pubspec.flutterKey: ?flutter};
  }

  /// The YAML map in the file at [path]; null when it can't be read or
  /// holds none.
  static Map<Object?, Object?>? _yamlAt(String path) =>
      switch (ProjectConfigReader.readOrNullSync(path)) {
        final text? => yamlMapOf(text),
        null => null,
      };
}
