import 'package:fide/models/dart_analysis.dart';
import 'package:fide/services/agent_reports.dart';
import 'package:fide/services/build_checker.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/services/test_suite_inspector.dart';
import 'package:flutter_test/flutter_test.dart';

const String _root = '/project';

/// `dart analyze` finding what [output] says.
class _FakeAnalyzer extends DartAnalyzer {
  _FakeAnalyzer(this.output) : super(const ProcessRunner());

  final String output;

  @override
  Future<DartAnalysis> analyze(
    String projectPath, {
    Future<void>? stop,
  }) async => DartAnalysis.parse(output, rootPath: projectPath);
}

/// `flutter test` printing [lines] on stdout, then exiting with
/// [exitCode], the paths it was given kept in [tested].
class _FakeBuilds extends FlutterBuildService {
  _FakeBuilds(this.lines, this.exitCode) : super(const ProcessRunner());

  final List<String> lines;

  final int exitCode;

  final List<List<String>> tested = [];

  @override
  Future<int> test(
    String projectPath,
    BuildOutput output, {
    List<String> paths = const [],
    bool coverage = false,
  }) async {
    tested.add(paths);
    lines.forEach(output.onOutput);
    return exitCode;
  }
}

void main() {
  group('diagnostics', () {
    final checker = BuildChecker(
      _FakeAnalyzer(
        [
          '   info - lib/a.dart:9:1 - Sort members. - sort_members',
          'warning - lib/a.dart:4:3 - Unused field. - unused_field',
          '  error - lib/a.dart:2:5 - Undefined name. - undefined_identifier',
          '  error - lib/b.dart:1:1 - Missing file. - uri_does_not_exist',
        ].join('\n'),
      ),
      _FakeBuilds(const [], 0),
    );

    /// The report of what `dart analyze` finds under [path].
    Future<String> reportOf(String path) async => AgentReports.diagnostics(
      await checker.diagnosticsUnder(_root, path, AiCancelToken()),
      projectPath: _root,
      path: path,
    );

    test('lists the findings of a file, errors first', () async {
      expect(
        await reportOf('lib/a.dart'),
        'lib/a.dart:2: error: Undefined name. (undefined_identifier)\n'
        'lib/a.dart:4: warning: Unused field. (unused_field)\n'
        'lib/a.dart:9: info: Sort members. (sort_members)',
      );
    });

    test('lists those of a folder, and says when it finds none', () async {
      expect(
        await checker.diagnosticsUnder(_root, 'lib', AiCancelToken()),
        hasLength(4),
      );

      expect(await reportOf('test'), 'dart analyze finds no problem in test.');
    });
  });

  group('run_tests', () {
    /// The report of a test run printing [lines], exiting with [exitCode].
    Future<String> reportOf(List<String> lines, {int exitCode = 0}) async {
      final builds = _FakeBuilds(lines, exitCode);
      final outcome = await TestRunner(
        builds,
        const TestSuiteInspector(ProjectFileWalker()),
      ).runCollected(_root, 'test/cart_test.dart');
      expect(builds.tested, [
        ['test/cart_test.dart'],
      ]);
      return AgentReports.testRun(outcome);
    }

    test('says the tests passed, with the line the run ends on', () async {
      expect(
        await reportOf(['00:01 +3: loading', '00:02 +3: All tests passed!']),
        'Tests passed. 00:02 +3: All tests passed!',
      );
    });

    test('gives each failure with its stack trace, not the rest', () async {
      final report = await reportOf([
        '00:01 +0: loading test/cart_test.dart',
        '══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞══',
        'Expected: <3>',
        '  Actual: <2>',
        '#0      main.<anonymous closure> (test/cart_test.dart:9:5)',
        '═══════════════════════════════════════════════════',
        '00:02 +0 -1: Some tests failed.',
      ], exitCode: 1);

      expect(report, startsWith('Tests failed:\n══╡ EXCEPTION CAUGHT'));
      expect(report, contains('  Actual: <2>'));
      expect(report, contains('test/cart_test.dart:9:5'));
      expect(report, isNot(contains('loading')));
    });
  });
}
