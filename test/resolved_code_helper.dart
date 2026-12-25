import 'dart:io';

import 'package:fide/services/reference_finder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package_test_support.dart';
import 'test_files.dart';

/// The Dart SDK bundled with the Flutter running the tests, found without
/// launching flutter.
final String testDartSdkPath = p.join(
  Platform.environment['FLUTTER_ROOT']!,
  'bin',
  'cache',
  'dart-sdk',
);

/// The name of the package [tempPackage] makes.
const String testPackageName = 'demo';

/// The code of the project at [project] resolved and kept, as the app's
/// project-wide analyses get it, for the test calling it: its analysis
/// stops when the test ends.
ReferenceFinder resolvedCodeOf(String project) {
  final finder = ReferenceFinder(
    projectPath: project,
    dartSdkPath: () async => testDartSdkPath,
  );
  addTearDown(finder.dispose);
  return finder;
}

/// The path of a new temporary package named [testPackageName] ([tempDir]
/// named after [prefix]), unpublished as an app is: its pubspec, and a
/// package config giving its libraries `package:` URIs, as the resolver
/// reads them, and each of [packages] (a name, then its folder relative
/// to the project) its own.
String tempPackage(String prefix, {Map<String, String> packages = const {}}) {
  final project = tempDir(prefix).path;
  writeFile(
    p.join(project, 'pubspec.yaml'),
    'name: $testPackageName\npublish_to: none\n',
  );
  writePackageConfig(project, {
    testPackageName: '../',
    for (final MapEntry(:key, :value) in packages.entries) key: '../$value',
  });
  return project;
}
