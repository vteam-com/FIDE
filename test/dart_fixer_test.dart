import 'dart:async';
import 'dart:io';

import 'package:fide/services/dart_fixer.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_code_formatter.dart';
import 'fake_process_runner.dart';
import 'test_files.dart';

/// The Dart tool the fixer is given.
const String _dart = '/sdk/bin/dart';

/// The exit code of a failed run.
const int _failed = 65;

/// The fixer running `dart` through [runner].
DartFixer _fixer(ProcessRunner runner) =>
    DartFixer(runner, const FakeCodeFormatter(), () async => _dart);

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
        final runner = ScriptedProcessRunner(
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
      final runner = ScriptedProcessRunner(
        stdout: 'lib/a.dart\n  unused_import - 2 fixes\n',
        stderr: 'Could not resolve',
        exitCode: _failed,
      );

      expect(await _fixer(runner).fixableCodes('/demo'), isNull);
    });
  });

  group('DartFixer.apply', () {
    final project = useTempDir('fide_dart_fixer_');

    setUp(() {
      writeFile(p.join(project().path, 'pubspec.yaml'), 'name: demo\n');
    });

    test('returns the files changed, without their self-imports, '
        'each read in its own package, and formatted', () async {
      final app = p.join(project().path, 'lib', 'a.dart');
      final core = p.join(project().path, 'packages', 'core', 'lib', 'b.dart');
      writeFile(
        p.join(project().path, 'packages', 'core', 'pubspec.yaml'),
        'name: core\n',
      );
      writeFile(
        app,
        "import 'package:demo/a.dart' as prefix0;\n"
        'class A {}\n'
        'final prefix0.A a = A();\n\n\n',
      );
      writeFile(
        core,
        "import 'package:core/b.dart' as prefix0;\n"
        'class B {}\n'
        'final prefix0.B b = B();\n',
      );
      final runner = ScriptedProcessRunner(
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
          .apply(project().path, {'always_specify_types'});

      expect(changed, [app, core]);
      expect(runner.ran, [
        ('$_dart fix --apply --code=always_specify_types', project().path),
      ]);
      expect(File(app).readAsStringSync(), 'class A {}\nfinal A a = A();\n');
      expect(File(core).readAsStringSync(), 'class B {}\nfinal B b = B();\n');
    });

    test('throws with the tool\'s message when dart fix fails', () async {
      final runner = ScriptedProcessRunner(
        stderr: 'No pubspec.yaml found\n',
        exitCode: _failed,
      );

      await expectLater(
        _fixer(runner).apply(project().path, {'unused_import'}),
        throwsA(
          isA<Exception>().having(
            (error) => '$error',
            'message',
            contains('Failed to apply dart fix: No pubspec.yaml found'),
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
