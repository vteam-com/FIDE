import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/compile_fix_result.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/services/compile_error_fixer.dart';
import 'package:fide/services/quick_fix_handler.dart';
import 'package:fide/services/server_fix_finder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_code_formatter.dart';
import 'fake_compile_errors.dart';
import 'test_files.dart';

void main() {
  final project = useTempDir('fide_server_fixes_');

  /// The project's files, by path relative to it.
  String pathOf(String file) => p.join(project().path, file);

  /// The fixer reading its errors and fixes from [errors] alone.
  CompileErrorFixer fixerOf(FakeCompileErrors errors) => CompileErrorFixer(
    start: (_) async => errors,
    finders: (path, source) => [ServerFixFinder(source, path)],
    formatter: const FakeCodeFormatter(),
  );

  /// Writes [files], then fixes the errors [wrong] tells in them.
  Future<(CompileFixResult, FakeCompileErrors)> fixed(
    Map<String, String> files,
    Map<String, FakeError> wrong,
  ) async {
    writeFiles(project().path, {'pubspec.yaml': 'name: shop\n', ...files});
    final errors = FakeCompileErrors([
      for (final file in files.keys) pathOf(file),
    ], wrong);
    return (await fixerOf(errors).fix(project().path), errors);
  }

  String read(String file) => File(pathOf(file)).readAsStringSync();

  test('undoes a wrong fix alone, keeping those made with it', () async {
    final (result, errors) = await fixed(
      {
        'lib/a.dart': 'final a = lenght;\n',
        'lib/b.dart': 'final b = colour;\n',
        'lib/c.dart': 'final c = heigth;\n',
      },
      {
        'lenght': FakeError.undefined('length'),
        // Written as offered, it is another error
        'colour': FakeError.undefined('colours'),
        'colours': FakeError.undefined(),
        'heigth': FakeError.undefined('height'),
      },
    );

    expect(read('lib/a.dart'), 'final a = length;\n');
    expect(read('lib/b.dart'), 'final b = colour;\n');
    expect(read('lib/c.dart'), 'final c = height;\n');
    expect(result.changedFiles, [pathOf('lib/a.dart'), pathOf('lib/c.dart')]);
    expect(result.done, hasLength(2));
    expect(result.left.single.subject, 'colour');
    expect(errors.isDisposed, isTrue);
  });

  test('asks once about a name nothing declares, however many files write it, '
      'and still reaches the errors after them', () async {
    final uses = AppMetric.compileErrorsFixedAtOnce + 1;
    final (result, errors) = await fixed(
      {
        for (var file = 0; file < uses; file++)
          'lib/use_$file.dart': 'final use$file = Deleted.value;\n',
        'lib/z.dart': 'final z = lenght;\n',
      },
      {
        'Deleted': FakeError.undefined(),
        'lenght': FakeError.undefined('length'),
      },
    );

    expect(errors.asked, ['use_0.dart Deleted', 'z.dart lenght']);
    expect(read('lib/z.dart'), 'final z = length;\n');
    expect(result.left, hasLength(uses));
  });

  test('drops a const only from a file with no other error', () async {
    final (result, _) = await fixed(
      {
        'lib/a.dart': 'final a = const Box(now);\n',
        'lib/b.dart': 'final b = const Box(now, Deleted.value);\n',
      },
      {
        'const Box': FakeError(
          'const_with_non_constant_argument',
          offers: (error) => [
            FakeCompileErrors.replacing(error, 'Box', kind: 'remove.const'),
          ],
        ),
        'Deleted': FakeError.undefined(),
      },
    );

    expect(read('lib/a.dart'), 'final a = Box(now);\n');
    expect(read('lib/b.dart'), contains('const Box'));
    expect(result.left, hasLength(2));
  });

  test('imports, of several libraries, the one the project takes the name '
      'from, and none when that is a tie', () async {
    /// A class two libraries declare, one of them being the file's to use.
    FakeError declaredIn(List<String> libraries, {required String right}) =>
        FakeError(
          'undefined_class',
          offers: (error) => [
            for (final library in libraries)
              FakeCompileErrors.importing(error, 'package:shop/$library'),
          ],
          clearedBy: right,
        );
    final (result, _) = await fixed(
      {
        'lib/a.dart': 'Object? a() => Stock.a;\n',
        'lib/b.dart': 'Object? b() => Other.b;\n',
        // Takes Stock from one of them, and nothing tells of Other
        'lib/c.dart': "import 'stock.dart';\n\nfinal c = [Stock];\n",
      },
      {
        'Stock': declaredIn([
          'old/stock.dart',
          'stock.dart',
        ], right: "stock.dart'"),
        'Other': declaredIn(['x.dart', 'y.dart'], right: "x.dart'"),
      },
    );

    expect(
      read('lib/a.dart'),
      "import 'package:shop/stock.dart';\n\nObject? a() => Stock.a;\n",
    );
    expect(read('lib/b.dart'), 'Object? b() => Other.b;\n');
    expect(result.left.single.subject, 'Other');
  });

  group('Fix Compile Errors', () {
    /// Runs the fix over a file writing [code], where only `lenght` is
    /// wrong and fixed, and `Deleted` wrong and not.
    Future<({QuickFixOutcome? outcome, List<String> done})> run(
      String code,
    ) async {
      writeFiles(project().path, {
        'pubspec.yaml': 'name: shop\n',
        'lib/a.dart': code,
      });
      final done = <String>[];
      final handler = FixCompileErrorsHandler(
        fixerOf(
          FakeCompileErrors(
            [pathOf('lib/a.dart')],
            {
              'lenght': FakeError.undefined('length'),
              'Deleted': FakeError.undefined(),
            },
          ),
        ),
      );
      final outcome = await handler.run(
        QuickFixRequest(
          projectPath: project().path,
          analyze: () => throw StateError('It reads no fCheck analysis'),
          confirm: (_) async => true,
          onFilesDone: (paths, {required succeeded}) => done.addAll(paths),
        ),
      );
      return (outcome: outcome, done: done);
    }

    test('tells the files fixed and the errors left', () async {
      final (:outcome, :done) = await run(
        'final a = lenght;\nfinal b = Deleted.b;\n',
      );
      expect(
        outcome?.summary,
        '${QuickFix.fixCompileErrors.label}: fixed 1 file · 1 error left',
      );
      expect(outcome?.changedFiles, [pathOf('lib/a.dart')]);
      expect(done, outcome?.changedFiles);
    });

    test('tells there is nothing it is sure of, or nothing at all', () async {
      final unsure = await run('final b = Deleted.b;\n');
      expect(unsure.outcome?.summary, contains('single right fix · 1 error'));
      expect(unsure.outcome?.changedFiles, isEmpty);
      expect(
        (await run('final a = 1;\n')).outcome?.summary,
        contains('Nothing'),
      );
    });
  });
}
