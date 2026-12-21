import 'dart:convert';
import 'dart:io';

import 'package:fide/models/dead_package_issues.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/services/dead_package_analyzer.dart';
import 'package:fide/services/pubspec_upgrader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// The pubspec.yaml of the app under test.
const String _pubspec = '''
name: demo
publish_to: 'none'
dependencies:
  flutter:
    sdk: flutter
  used: ^1.0.0
  avatar: ^1.0.2
  conditional: ^1.0.0
  native: ^1.0.0
  native_android: ^1.0.0
  sqlite3_flutter_libs: ^0.5.0
  recaptcha: ^18.0.0
  maven_sdk: ^1.0.0
  apple_only: ^1.0.0
  icons: ^1.0.0
  kept: ^1.0.0 # ignore: fcheck_dead_package
dev_dependencies:
  lints: ^6.0.0
  runner: ^2.0.0
  builder: ^1.0.0
  plugin_lint: ^1.0.0
  in_test: ^1.0.0
  unused_dev: ^1.0.0
''';

/// The pubspec.yaml of a stub plugin.
const String _plugin = 'name: plugin\nflutter:\n  plugin: {}\n';

/// Each stub package's files, by package name: path to content.
const Map<String, Map<String, String>> _packages = {
  'used': {},
  'avatar': {},
  'conditional': {},
  'native': {'pubspec.yaml': 'name: native\nflutter:\n  plugin: {}\n'},
  'native_android': {
    'pubspec.yaml':
        'name: native_android\nflutter:\n  plugin:\n    implements: native\n',
  },
  'sqlite3_flutter_libs': {
    'pubspec.yaml': _plugin,
    'darwin/sqlite3_flutter_libs.podspec':
        "  s.ios.dependency 'Flutter'\n  s.dependency 'sqlite3/fts5'\n",
  },
  'recaptcha': {
    'pubspec.yaml': _plugin,
    'ios/recaptcha/Package.swift':
        '.package(\n  url: "https://github.com/g/recaptcha-sdk.git",\n)\n',
  },
  'maven_sdk': {
    'pubspec.yaml': _plugin,
    'android/build.gradle.kts':
        'dependencies {\n  implementation("com.example:sdk:1.0")\n}\n',
  },
  'apple_only': {
    'pubspec.yaml': _plugin,
    'darwin/apple_only.podspec':
        "  s.ios.dependency 'Flutter'\n  s.dependency 'native'\n",
    'darwin/apple_only/Package.swift':
        '.package(name: "FlutterFramework", path: "../FlutterFramework")\n',
    'android/build.gradle':
        'dependencies {\n'
        '  implementation "androidx.browser:browser:1.8.0"\n'
        '  testImplementation "junit:junit:4.13"\n'
        '}\n',
  },
  'icons': {'pubspec.yaml': 'name: icons\nflutter:\n  fonts: []\n'},
  'kept': {},
  'lints': {},
  'runner': {'bin/runner.dart': 'void main() {}\n'},
  'builder': {'build.yaml': 'builders:\n  b: {}\n'},
  'plugin_lint': {},
  'in_test': {},
  'unused_dev': {},
  'intl': {},
};

/// Writes [content] at [path], making its folders.
void _write(String path, String content) => File(path)
  ..createSync(recursive: true)
  ..writeAsStringSync(content);

void main() {
  late Directory root;
  late String project;

  setUp(() {
    root = Directory.systemTemp.createTempSync('fide_dead_packages_');
    project = p.join(root.path, 'app');
    _write(p.join(project, 'pubspec.yaml'), _pubspec);
    _write(p.join(project, 'lib', 'main.dart'), '''
import 'package:flutter/material.dart';
import 'package:used/used.dart';
export 'stub.dart' if (dart.library.io) 'package:conditional/io.dart';
''');
    _write(
      p.join(project, 'test', 'a_test.dart'),
      "import 'package:in_test/in_test.dart';\n",
    );
    _write(
      p.join(project, 'analysis_options.yaml'),
      'include: package:lints/recommended.yaml\n'
      'plugins:\n  plugin_lint: ^1.0.0\n',
    );
    for (final MapEntry(key: name, value: files) in _packages.entries) {
      final folder = p.join(root.path, 'packages', name);
      _write(
        p.join(folder, 'pubspec.yaml'),
        files['pubspec.yaml'] ?? 'name: $name\n',
      );
      for (final MapEntry(key: path, value: content) in files.entries) {
        _write(p.join(folder, path), content);
      }
    }
    _write(
      p.join(project, '.dart_tool', 'package_config.json'),
      jsonEncode({
        'configVersion': 2,
        'packages': [
          for (final name in _packages.keys)
            {'name': name, 'rootUri': '../../packages/$name'},
        ],
      }),
    );
  });

  tearDown(() => root.deleteSync(recursive: true));

  group('DeadPackageAnalyzer', () {
    // A plugin bundling a native library (a pod, a fetched Swift package,
    // a Maven artifact) is kept, as other native code may use it; one
    // bundling none only answers its own Dart API
    test('finds the packages nothing imports, runs or loads', () {
      final report = const DeadPackageAnalyzer().analyze(project);

      expect(
        [
          for (final package in report.packages)
            (package.name, package.isDev, package.isPlugin),
        ],
        [
          ('avatar', false, false),
          ('native', false, true),
          ('apple_only', false, true),
          ('unused_dev', true, false),
        ],
      );
      expect(report.packages.first.line, 7);
      expect(report.names, ['avatar', 'native', 'apple_only', 'unused_dev']);
    });

    test('judges nothing before pub get', () {
      File(p.join(project, '.dart_tool', 'package_config.json')).deleteSync();

      expect(const DeadPackageAnalyzer().analyze(project).packages, isEmpty);
    });

    test('keeps the localization packages gen-l10n needs', () {
      _write(
        p.join(project, 'pubspec.yaml'),
        _pubspec.replaceFirst(
          'dependencies:',
          'flutter:\n  generate: true\ndependencies:\n  intl: any',
        ),
      );

      expect(
        const DeadPackageAnalyzer()
            .analyze(project)
            .packages
            .map((package) => package.name),
        isNot(contains('intl')),
      );
    });

    test('lists them as an issue offering the fix, not the AI', () {
      final issue = const DeadPackageAnalyzer()
          .analyze(project)
          .issue(project)!;

      expect(issue.quickFixes, [QuickFix.removeDeadPackages]);
      expect(issue.aiVerb, isNull);
      expect(issue.findings.map((finding) => finding.text), [
        'avatar',
        'native · plugin bundling no native library',
        'apple_only · plugin bundling no native library',
        'unused_dev · dev dependency',
      ]);
    });
  });

  test('PubspecUpgrader.remove drops direct and dev dependencies', () {
    final removal = PubspecUpgrader.remove(_pubspec, [
      'avatar',
      'unused_dev',
      'missing',
    ]);

    expect(removal.removed, ['avatar', 'unused_dev']);
    expect(removal.yaml, isNot(contains('avatar')));
    expect(removal.yaml, isNot(contains('unused_dev')));
    expect(removal.yaml, contains('# ignore: fcheck_dead_package'));
  });
}
