import 'dart:isolate';

import 'package:fide/models/dart_package_config.dart';
import 'package:fide/models/json_map.dart';
import 'package:fide/models/package_holds.dart';
import 'package:fide/models/package_manifest.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pub_listing.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/models/yaml_map.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/pub_dev.dart';
import 'package:path/path.dart' as p;

/// Reads who holds a project's packages back from their latest versions
/// ([PackageHolds]), offline: the pubspec of each package pub resolved,
/// found through the package config, the pubspec of each latest version,
/// from the version listing pub keeps in its cache, which `flutter pub
/// outdated` refreshes, and the SDKs installed, from the Flutter SDK's
/// version file. Nothing leaves the computer.
class PackageHoldReader {
  /// Creates the reader, finding pub's cached listings through [_pubDev].
  const PackageHoldReader(this._pubDev);

  final PubDev _pubDev;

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

  /// Who holds back the packages of [report] whose latest version doesn't
  /// resolve, in the project at [projectPath], and the overrides pub
  /// reads; read in a background isolate, as it reads the pubspec of
  /// every package resolved.
  Future<PackageHolds> read(String projectPath, PubOutdated report) {
    final held = report.latestHeldBack;
    final listings = {
      for (final package in held)
        if (_pubDev.cachedListing(package.name) case final file?)
          package.name: file.path,
    };
    return Isolate.run(() => readSync(projectPath, held, listings: listings));
  }

  /// [read] on the calling isolate, for the packages [held], the listing
  /// of each read from [listings], their paths by name.
  static PackageHolds readSync(
    String projectPath,
    List<PubOutdatedPackage> held, {
    Map<String, String> listings = const {},
  }) {
    final pubspec =
        ProjectConfigReader.pubspecIn(projectPath) ?? Pubspec.parse('');
    final overrides = switch (ProjectConfigReader.readIfExistsSync(
      ProjectPaths(projectPath).pubspecOverrides,
    )) {
      final yaml? => Pubspec.parse(yaml),
      null => null,
    };
    if (held.isEmpty) {
      return PackageHolds.of(
        const [],
        pubspec: pubspec,
        pubspecOverrides: overrides,
      );
    }
    final config = ProjectConfigReader.packageConfigIn(projectPath);
    return PackageHolds.of(
      held,
      pubspec: pubspec,
      pubspecOverrides: overrides,
      locked: _locked(config, project: pubspec.name),
      latest: {
        for (final package in held)
          package.name: ?_latest(package, listings[package.name]),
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

  /// The manifest of [package]'s latest version, from the listing at
  /// [listing]; null when it can't be read or lists no such version.
  static PackageManifest? _latest(
    PubOutdatedPackage package,
    String? listing,
  ) {
    final text = listing == null
        ? null
        : ProjectConfigReader.readOrNullSync(listing);
    final release = PubListing.release(
      text == null ? null : jsonMapOf(text),
      package.latest,
    );
    final pubspec = release?[PubListing.pubspecKey];
    return pubspec is Map ? PackageManifest.of(pubspec) : null;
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
