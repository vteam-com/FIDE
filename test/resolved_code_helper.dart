import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:analyzer/error/error.dart';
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

/// The diagnostics the Dart analyzer gives the [folders] of the project at
/// [project], those at least as severe as [least].
Future<List<Diagnostic>> diagnosticsOf(
  String project, {
  List<String> folders = const ['lib'],
  DiagnosticSeverity least = DiagnosticSeverity.ERROR,
}) async {
  final collection = AnalysisContextCollection(
    includedPaths: [for (final folder in folders) p.join(project, folder)],
    sdkPath: testDartSdkPath,
  );
  final found = <Diagnostic>[];
  for (final context in collection.contexts) {
    for (final path in context.contextRoot.analyzedFiles()) {
      if (!path.endsWith('.dart')) continue;
      final result = await context.currentSession.getErrors(path);
      if (result is! ErrorsResult) continue;
      found.addAll(
        result.diagnostics.where(
          (diagnostic) =>
              diagnostic.diagnosticCode.severity.compareTo(least) >= 0,
        ),
      );
    }
  }
  return found;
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
