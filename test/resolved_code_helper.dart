import 'dart:io';

import 'package:fide/services/reference_finder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// The Dart SDK bundled with the Flutter running the tests, found without
/// launching flutter.
final String testDartSdkPath = p.join(
  Platform.environment['FLUTTER_ROOT']!,
  'bin',
  'cache',
  'dart-sdk',
);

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
