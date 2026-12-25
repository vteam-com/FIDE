import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/json_map.dart';
import 'package:fide/models/project_paths.dart';
import 'package:path/path.dart' as p;

/// The packages a Dart project resolves, as `pub get` writes them in its
/// `.dart_tool/package_config.json`: the `lib` folder of each, so a
/// `package:` URI maps to its file, the root of each, holding its
/// pubspec.yaml, and the Flutter SDK's folder.
class DartPackageConfig {
  /// Creates the config.
  const DartPackageConfig({
    this.libFolders = const {},
    this.roots = const {},
    this.flutterRoot,
  });

  /// The config file's path, relative to the project.
  static const String file =
      '${ProjectPaths.dartToolFolder}/package_config.json';

  /// Where a package's libraries are, in its root, when the config doesn't
  /// say.
  static const String _defaultPackageUri = 'lib/';

  /// Each package's `lib` folder, absolute, by package name.
  final Map<String, String> libFolders;

  /// Each package's root folder, absolute, by package name.
  final Map<String, String> roots;

  /// The Flutter SDK's folder; null when the config doesn't name it.
  final String? flutterRoot;

  /// Parses [json], the config at the absolute path [configPath], whose
  /// relative root URIs it resolves against; empty when [json] isn't a
  /// package config.
  factory DartPackageConfig.parse(String json, {required String configPath}) {
    final decoded = jsonMapOf(json);
    if (decoded == null) return const DartPackageConfig();
    final base = Uri.file(configPath);
    Uri folder(Uri from, String uri) =>
        from.resolve(uri.endsWith('/') ? uri : '$uri/');
    String path(Uri uri) => p.normalize(uri.toFilePath());
    final packages = decoded['packages'];
    final flutterRoot = decoded['flutterRoot'];
    final entries = [
      if (packages is List)
        for (final package in packages.whereType<Map<String, Object?>>())
          if ((package['name'], package['rootUri']) case (
            final String name,
            final String rootUri,
          ))
            (
              name: name,
              root: folder(base, rootUri),
              lib: package['packageUri'] as String? ?? _defaultPackageUri,
            ),
    ];
    return DartPackageConfig(
      libFolders: {
        for (final (:name, :root, :lib) in entries)
          name: path(folder(root, lib)),
      },
      roots: {for (final (:name, :root, lib: _) in entries) name: path(root)},
      flutterRoot: flutterRoot is String
          ? path(folder(base, flutterRoot))
          : null,
    );
  }

  /// The file the `package:` [uri] names; null for a library of the SDK,
  /// of a package the config doesn't list, or any other URI.
  String? pathOf(String uri) {
    final name = packageOfUri(uri);
    final inLib = libPathOfUri(uri, name);
    final folder = libFolders[name];
    if (inLib == null || folder == null || _isInSdk(folder)) return null;
    return p.joinAll([folder, ...p.posix.split(inLib)]);
  }

  /// Whether [uri] names a library of the SDK: a `dart:` one or one of a
  /// package of the Flutter SDK, such as `package:flutter/material.dart`.
  bool isSdk(String uri) {
    if (uri.startsWith(dartScheme)) return true;
    final name = packageOfUri(uri);
    return name != null && isSdkPackage(name);
  }

  /// Whether the package [name] is one of the Flutter SDK's, such as
  /// `flutter` or `flutter_test`; false for one the config doesn't list.
  bool isSdkPackage(String name) {
    final folder = libFolders[name] ?? roots[name];
    return folder != null && _isInSdk(folder);
  }

  /// The `package:` URI of the file at [path]; null outside every
  /// package's `lib` folder.
  String? uriOf(String path) {
    for (final MapEntry(key: name, value: folder) in libFolders.entries) {
      if (p.isWithin(folder, path)) {
        return packageUriOf(name, p.relative(path, from: folder));
      }
    }
    return null;
  }

  /// Whether [folder] is in the Flutter SDK.
  bool _isInSdk(String folder) {
    final root = flutterRoot;
    return root != null && p.isWithin(root, folder);
  }
}
