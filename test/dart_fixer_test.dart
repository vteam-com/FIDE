import 'dart:async';
import 'dart:io';

import 'package:fide/services/dart_fixer.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_code_formatter.dart';

/// The Dart tool the fixer is given.
const String _dart = '/sdk/bin/dart';

/// The exit code of a failed run.
const int _failed = 65;

/// Answers each run with [stdout] and [exitCode], recording each command
/// and the folder it ran in, and each stop it was given.
class _ScriptedRunner extends ProcessRunner {
  _ScriptedRunner({this.stdout = '', this.stderr = '', this.exitCode = 0});

  final String stdout;

  final String stderr;

  final int exitCode;

  /// Each command run, with its folder.
  final List<(String, String?)> ran = [];

  /// The stop of each `runUntil`.
  final List<Future<void>?> stops = [];

  ProcessResult _answer(
    String executable,
    List<String> arguments,
    String? workingDirectory,
  ) {
    ran.add(([executable, ...arguments].join(' '), workingDirectory));
    return ProcessResult(0, exitCode, stdout, stderr);
  }

  @override
  Future<ProcessResult> run(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = false,
    Map<String, String> environment = const {},
  }) async => _answer(executable, arguments, workingDirectory);

  @override
  Future<ProcessResult> runUntil(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Future<void>? stop,
  }) async {
    stops.add(stop);
    return _answer(executable, arguments, workingDirectory);
  }
}

/// The fixer running `dart` through [runner].
DartFixer _fixer(ProcessRunner runner) =>
    DartFixer(runner, const FakeCodeFormatter(), () async => _dart);

/// Writes [content] at [path], making its folders.
void _write(String path, String content) => File(path)
  ..createSync(recursive: true)
  ..writeAsStringSync(content);

void main() {
  group('DartFixer.applyArguments', () {
    test('names each code, then the target when given', () {
      expect(DartFixer.applyArguments(['a_code', 'b_code'], target: 'lib'), [
        'fix',
        '--apply',
        '--code=a_code',
        '--code=b_code',
        'lib',
      ]);
      expect(DartFixer.applyArguments(const []), ['fix', '--apply']);
    });
  });

  group('DartFixer.fixableCodes', () {
    test(
      'reads the codes of a dry run in the project, until stopped',
      () async {
        final runner = _ScriptedRunner(
          stdout: 'lib/a.dart\n  unused_import - 2 fixes\n',
        );
        final stop = Completer<void>().future;

        final codes = await _fixer(runner).fixableCodes('/demo', stop: stop);

        expect(codes, {'unused_import'});
        expect(runner.ran, [('$_dart fix --dry-run', '/demo')]);
        expect(runner.stops, [stop]);
      },
    );

    test('is null when the dry run fails', () async {
      final runner = _ScriptedRunner(
        stdout: 'lib/a.dart\n  unused_import - 2 fixes\n',
        stderr: 'Could not resolve',
        exitCode: _failed,
      );

      expect(await _fixer(runner).fixableCodes('/demo'), isNull);
    });
  });

  group('DartFixer.apply', () {
    late Directory project;

    setUp(() {
      project = Directory.systemTemp.createTempSync('fide_dart_fixer_');
      _write(p.join(project.path, 'pubspec.yaml'), 'name: demo\n');
    });

    tearDown(() => project.deleteSync(recursive: true));

    test('returns the files changed, without their self-imports, '
        'each read in its own package, and formatted', () async {
      final app = p.join(project.path, 'lib', 'a.dart');
      final core = p.join(project.path, 'packages', 'core', 'lib', 'b.dart');
      _write(
        p.join(project.path, 'packages', 'core', 'pubspec.yaml'),
        'name: core\n',
      );
      _write(
        app,
        "import 'package:demo/a.dart' as prefix0;\n"
        'class A {}\n'
        'final prefix0.A a = A();\n\n\n',
      );
      _write(
        core,
        "import 'package:core/b.dart' as prefix0;\n"
        'class B {}\n'
        'final prefix0.B b = B();\n',
      );
      final runner = _ScriptedRunner(
        stdout:
            'Computing fixes in demo...\n'
            'Applying fixes...\n\n'
            'lib/a.dart\n'
            '  always_specify_types • 1 fix\n\n'
            'packages/core/lib/b.dart\n'
            '  always_specify_types • 1 fix\n\n'
            '2 fixes made in 2 files.\n',
      );

      final changed = await _fixer(runner)
          .apply(project.path, {'always_specify_types'});

      expect(changed, [app, core]);
      expect(runner.ran, [
        ('$_dart fix --apply --code=always_specify_types', project.path),
      ]);
      expect(File(app).readAsStringSync(), 'class A {}\nfinal A a = A();\n');
      expect(File(core).readAsStringSync(), 'class B {}\nfinal B b = B();\n');
    });

    test('throws with the tool\'s message when dart fix fails', () async {
      final runner = _ScriptedRunner(
        stderr: 'No pubspec.yaml found\n',
        exitCode: _failed,
      );

      await expectLater(
        _fixer(runner).apply(project.path, {'unused_import'}),
        throwsA(
          isA<Exception>().having(
            (error) => '$error',
            'message',
            contains('dart fix failed: No pubspec.yaml found'),
          ),
        ),
      );
    });
  });

  group('DartFixer.fixableCodesIn', () {
    test('reads the codes a dry run proposes fixes for', () {
      const report = '''
Computing fixes in demo (dry run)...

4 proposed fixes in 2 files.

lib/a.dart
  extraneous_modifier - 3 fixes

lib/b.dart
  unused_import - 1 fix

To fix an individual diagnostic, run one of:
  dart fix --apply --code=extraneous_modifier
''';

      expect(DartFixer.fixableCodesIn(report), {
        'extraneous_modifier',
        'unused_import',
      });
    });

    test('reads nothing when nothing is fixable', () {
      expect(DartFixer.fixableCodesIn('Nothing to fix!'), isEmpty);
    });
  });

  group('DartFixer.withoutSelfImports', () {
    const project = '/demo';
    const path = '$project/lib/src/a.dart';

    test('drops the import of the file itself and its prefix', () {
      const fixed = '''
import 'package:demo/src/a.dart' as prefix0;

import 'b.dart';

class P {}

final prefix0.P p = P();
final Q q = Q();
''';

      expect(
        DartFixer.withoutSelfImports(
          fixed,
          path,
          packageRoot: project,
          packageName: 'demo',
        ),
        '''

import 'b.dart';

class P {}

final P p = P();
final Q q = Q();
''',
      );
    });

    test('drops a relative import of the file itself', () {
      expect(
        DartFixer.withoutSelfImports(
          "import 'a.dart' as prefix1;\nfinal prefix1.P p = P();\n",
          path,
          packageRoot: project,
          packageName: 'demo',
        ),
        'final P p = P();\n',
      );
    });

    test('keeps prefixed imports of other files', () {
      const other =
          "import 'package:demo/src/b.dart' as prefix0;\n"
          'final prefix0.Q q = prefix0.Q();\n';

      expect(
        DartFixer.withoutSelfImports(
          other,
          path,
          packageRoot: project,
          packageName: 'demo',
        ),
        other,
      );
    });

    test('drops the self-import of a file in a nested package', () {
      const nested = '$project/packages/core/lib/a.dart';
      expect(
        DartFixer.withoutSelfImports(
          "import 'package:core/a.dart' as prefix0;\n"
          'final prefix0.P p = P();\n',
          nested,
          packageRoot: '$project/packages/core',
          packageName: 'core',
        ),
        'final P p = P();\n',
      );
    });

    test("keeps another package's import at the same path", () {
      const other =
          "import 'package:other/src/a.dart' as prefix0;\n"
          'final prefix0.P p = prefix0.P();\n';

      expect(
        DartFixer.withoutSelfImports(
          other,
          path,
          packageRoot: project,
          packageName: 'demo',
        ),
        other,
      );
    });
  });
}
