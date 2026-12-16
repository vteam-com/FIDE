import 'dart:io';

import 'package:fide/models/dart_analysis.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/dart_language_server.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/login_shell_environment.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Longest the real server may take to analyze the small test project.
const Duration _analysisTimeout = Duration(seconds: 60);

/// Longest each test may run: the analysis wait, then `dart analyze`.
const Duration _testTimeout = Duration(minutes: 2);

/// How often [_until] checks its condition.
const Duration _pollInterval = Duration(milliseconds: 50);

/// Waits until [condition] holds, failing after [_analysisTimeout].
Future<void> _until(bool Function() condition) async {
  final deadline = DateTime.now().add(_analysisTimeout);
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) fail('Timed out waiting');
    await Future<void>.delayed(_pollInterval);
  }
}

/// The project's files, by path from its folder: an error, a warning, info
/// lints, an options and a pubspec diagnostic, one pointing at another
/// file, in lib, a part, generated code, test, tool, bin and a folder the
/// options exclude.
const Map<String, String> _files = {
  'pubspec.yaml':
      'name: probe\n'
      'publish_to: none\n'
      'environment:\n'
      '  sdk: ^3.0.0\n'
      'dependencies:\n'
      '  path: any\n'
      '  meta: any\n',
  'analysis_options.yaml':
      'analyzer:\n'
      '  exclude:\n'
      '    - excluded/**\n'
      'linter:\n'
      '  rules:\n'
      '    - sort_pub_dependencies\n'
      '    - always_specify_types\n'
      '    - camel_case_types\n'
      '    - not_a_real_lint\n',
  'lib/a.dart':
      "import 'dart:io';\n"
      '\n'
      "part 'src/a_part.dart';\n"
      '\n'
      '// TODO: left to do\n'
      'int f() {\n'
      '  var unused = 3;\n'
      '  String s = 1;\n'
      '  return 0;\n'
      "  print('dead');\n"
      '}\n'
      '\n'
      'void _neverUsed() {}\n'
      '\n'
      'class Bad_name {}\n'
      '\n'
      'int twice = 1;\n',
  'lib/src/a_part.dart': "part of '../a.dart';\n\nvar y = 2;\nint twice = 2;\n",
  'lib/gen/b.g.dart': '// GENERATED CODE - DO NOT MODIFY BY HAND\nvar g = 1;\n',
  'test/a_test.dart':
      "import 'package:probe/a.dart';\n"
      '\n'
      'void main() {\n'
      '  final t = f();\n'
      '}\n',
  'tool/t.dart': 'void main() { final z = 1; }\n',
  'bin/b.dart': 'void main() { undefinedThing(); }\n',
  'excluded/e.dart': 'void main() { undefinedExcluded(); }\n',
};

/// The real `dart language-server` and `dart analyze` on the same project.
void main() {
  late Directory project;
  late DartLanguageServer server;

  setUpAll(() async {
    final temp = await Directory.systemTemp.createTemp('fide_lsp_analyze_');
    project = Directory(temp.resolveSymbolicLinksSync());
    for (final MapEntry(key: path, value: text) in _files.entries) {
      File(p.join(project.path, path))
        ..createSync(recursive: true)
        ..writeAsStringSync(text);
    }
    server = await DartLanguageServer.start(
      dart: FlutterSdk.dartExecutable,
      projectPath: project.path,
      environment: LoginShellEnvironment().load,
    );
    await _until(() => server.hasAnalyzed);
  });

  tearDownAll(() {
    server.dispose();
    project.deleteSync(recursive: true);
  });

  /// What `dart analyze` finds in the project.
  Future<DartAnalysis> analyze() =>
      const DartAnalyzer(ProcessRunner()).analyze(project.path);

  /// What the server finds in the project once settled.
  Future<DartAnalysis> fromServer() async => DartAnalysis.printed(
    (await server.settledDiagnostics())!,
    rootPath: project.path,
  );

  test('prints what dart analyze prints, every file and severity', () async {
    final expected = await analyze();
    final actual = await fromServer();

    expect(actual.output, expected.output);
    expect(actual.deduction, expected.deduction);
    expect(
      [for (final issue in actual.issues) issue.label],
      [for (final issue in expected.issues) issue.label],
    );
    expect(
      [
        for (final issue in actual.issues)
          for (final finding in issue.findings) finding.text,
      ],
      [
        for (final issue in expected.issues)
          for (final finding in issue.findings) finding.text,
      ],
    );
    // Every kind of file is covered, the excluded folder and TODOs left out
    expect(expected.output, contains('pubspec.yaml:'));
    expect(expected.output, contains('analysis_options.yaml:'));
    expect(expected.output, contains('test/a_test.dart:'));
    expect(expected.output, contains('lib/gen/b.g.dart:'));
    expect(expected.output, contains('The first definition of this name at'));
    expect(expected.output, isNot(contains('excluded/')));
  }, timeout: const Timeout(_testTimeout));

  test('reads a file it was told was written at once, as saved', () async {
    final tool = File(p.join(project.path, 'tool', 't.dart'));
    final original = tool.readAsStringSync();
    addTearDown(() => tool.writeAsStringSync(original));
    tool.writeAsStringSync('void main() { undefinedWritten(); }\n');
    server.didWrite([tool.path]);

    // Asked at once: its file watcher hasn't noticed the write yet
    final actual = await fromServer();

    expect(actual.output, contains('undefinedWritten'));
    expect(actual.output, (await analyze()).output);
  }, timeout: const Timeout(_testTimeout));
}
