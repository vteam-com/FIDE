import 'dart:convert';

import 'package:fide/services/pub_dev.dart';
import 'package:path/path.dart' as p;

import 'test_files.dart';

/// The version of the package config format pub writes.
const int _packageConfigVersion = 2;

/// Writes the package config of the project at [project], as pub does:
/// each of [packages], a name then its root URI (relative to the config's
/// `.dart_tool` folder, or a `file:` URI), its libraries in `lib/`, and the
/// Flutter SDK's [flutterRoot] URI when given.
void writePackageConfig(
  String project,
  Map<String, String> packages, {
  String? flutterRoot,
}) => writeFile(
  p.join(project, '.dart_tool', 'package_config.json'),
  jsonEncode({
    'configVersion': _packageConfigVersion,
    'packages': [
      for (final MapEntry(key: name, value: rootUri) in packages.entries)
        {'name': name, 'rootUri': rootUri, 'packageUri': 'lib/'},
    ],
    'flutterRoot': ?flutterRoot,
  }),
);

/// Writes the listing of [name] pub keeps in [pubCache]: each of
/// [releases], a version then its pubspec.
void writePubListing(
  String pubCache,
  String name,
  Map<String, Map<String, Object>> releases,
) => writeFile(
  PubDev.listingIn(pubCache, name)!.path,
  jsonEncode({
    'versions': [
      for (final MapEntry(key: version, value: pubspec) in releases.entries)
        {'version': version, 'pubspec': pubspec},
    ],
  }),
);
