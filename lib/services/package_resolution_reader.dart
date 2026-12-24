import 'dart:isolate';

import 'package:fide/models/dart_package_config.dart';
import 'package:fide/models/json_map.dart';
import 'package:fide/models/package_manifest.dart';
import 'package:fide/models/package_resolution.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pub_listing.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/models/yaml_map.dart';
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

  /// Where the Flutter SDK records its version and its Dart SDK's, from
  /// its root.
  static const List<String> _sdkVersionFile = [
    'bin',
    'cache',
    'flutter.version.json',
  ];

  /// Key of the Flutter SDK's version in [_sdkVersionFile].
  static const String _flutterVersionKey = 'frameworkVersion';

  /// Key of the Dart SDK's version in [_sdkVersionFile].
  static const String _dartVersionKey = 'dartSdkVersion';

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
    final overrides = switch (ProjectConfigReader.readIfExistsSync(
      ProjectPaths(projectPath).pubspecOverrides,
    )) {
      final yaml? => Pubspec.parse(yaml),
      null => null,
    };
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
          () => _listing(pubCache, name),
        );
        final release = PubListing.release(listing, version);
        final manifest = release?[PubListing.pubspecKey];
        return manifest is Map ? PackageManifest.of(manifest) : null;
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
    final flutterRoot = config.flutterRoot;
    return {
      for (final MapEntry(key: name, value: root) in config.roots.entries)
        if (name != project)
          if (_yamlAt(p.join(root, Pubspec.fileName)) case final pubspec?)
            name: PackageManifest.of(
              pubspec,
              isSdk: flutterRoot != null && p.isWithin(flutterRoot, root),
            ),
    };
  }

  /// The version listing of [package] pub keeps in the pub cache at
  /// [pubCache]; null when it can't be read.
  static Map<String, dynamic>? _listing(String? pubCache, String package) {
    final file = PubDev.listingIn(pubCache, package);
    final text = file == null
        ? null
        : ProjectConfigReader.readIfExistsSync(file.path);
    return text == null ? null : jsonMapOf(text);
  }

  /// The versions of the SDKs installed with the Flutter SDK at
  /// [flutterRoot], by `environment:` key; empty when unknown.
  static Map<String, String> _sdks(String? flutterRoot) {
    final text = flutterRoot == null
        ? null
        : ProjectConfigReader.readIfExistsSync(
            p.joinAll([flutterRoot, ..._sdkVersionFile]),
          );
    final versions = text == null ? null : jsonMapOf(text);
    return {
      if (versions?[_dartVersionKey] case final String dart)
        Pubspec.sdkKey: dart,
      if (versions?[_flutterVersionKey] case final String flutter)
        Pubspec.flutterKey: flutter,
    };
  }

  /// The YAML map in the file at [path]; null when it can't be read or
  /// holds none.
  static Map<Object?, Object?>? _yamlAt(String path) =>
      switch (ProjectConfigReader.readOrNullSync(path)) {
        final text? => yamlMapOf(text),
        null => null,
      };
}
