import 'dart:io';

import 'package:fcheck/fcheck.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/dead_code_remover.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/reference_finder.dart';
import 'package:fide/services/source_writer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory project;

  setUp(() {
    project = Directory(
      Directory.systemTemp
          .createTempSync('fide_dead_code_')
          .resolveSymbolicLinksSync(),
    );
    for (final MapEntry(key: path, value: content) in {
      'pubspec.yaml': 'name: sample\n',
      'lib/main.dart':
          "import 'package:sample/used.dart';\n\n"
          'void main() => used();\n',
      'lib/used.dart': '''
import 'dart:math';

/// Used.
void used() {
  final unused = max(1, 2);
  const inert = 3;
  print('used');
}

/// Never called.
void neverCalled() {}

/// Named by a test.
void testedOnly() {}

/// Never built.
class Gone {
  /// Never called either.
  void call() {}
}
''',
      'lib/dead.dart': 'void deadFunction() {}\n',
      'test/dead_test.dart':
          "import 'package:sample/dead.dart';\n\n"
          'void main() => deadFunction();\n',
      'test/used_test.dart':
          "import 'package:sample/used.dart';\n\n"
          'void main() => testedOnly();\n',
    }.entries) {
      File(p.join(project.path, path))
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    }
  });
  tearDown(() => project.deleteSync(recursive: true));

  test('deletes the dead files with the tests testing only them, removes '
      'the declarations nothing names, keeps the effect of an unused '
      "variable's value, and leaves what a test names", () async {
    final plan = await DeadCodeRemover.plan(
      project.path,
      AnalyzeFolder(project).analyze(),
    );

    expect(
      plan.deleted.map((path) => p.relative(path, from: project.path)),
      unorderedEquals(['lib/dead.dart', 'test/dead_test.dart']),
    );
    expect(plan.edited.keys.map(p.basename), ['used.dart']);
    expect(plan.edited.values.single, '''
import 'dart:math';

/// Used.
void used() {
  max(1, 2);
  print('used');
}


/// Named by a test.
void testedOnly() {}

''');
    expect(plan.kept, [
      'lib/used.dart:13 testedOnly: test/used_test.dart names it',
    ]);
  });

  test("removes a dead declaration's line with its trailing comment", () async {
    File(p.join(project.path, 'lib/used.dart')).writeAsStringSync('''
/// Used.
void used() {
  final unused = 0; // cached value
  print('used');
}
''');

    final plan = await DeadCodeRemover.plan(
      project.path,
      AnalyzeFolder(project).analyze(),
    );

    final edited = plan.edited.values.single;
    expect(edited, isNot(contains('cached value')));
    expect(edited, contains("  print('used');"));
  });

  test('keeps the code sharing a line with an unused variable', () async {
    File(p.join(project.path, 'lib/used.dart')).writeAsStringSync('''
import 'dart:math';

/// Used.
void used() {
  print('a'); final unused = max(1, 2); print('b');
}
''');

    final plan = await DeadCodeRemover.plan(
      project.path,
      AnalyzeFolder(project).analyze(),
    );

    expect(
      plan.edited.values.single,
      contains("  print('a'); max(1, 2); print('b');\n"),
    );
  });

  test(
    "keeps the comment after an unused variable's kept initializer",
    () async {
      File(p.join(project.path, 'lib/used.dart')).writeAsStringSync('''
import 'dart:math';

/// Used.
void used() {
  final unused = max(1, 2); // must run first
  print('used');
}
''');

      final plan = await DeadCodeRemover.plan(
        project.path,
        AnalyzeFolder(project).analyze(),
      );

      expect(
        plan.edited.values.single,
        contains('  max(1, 2); // must run first\n'),
      );
    },
  );

  test(
    "drops the suppression after an unused variable's kept initializer",
    () async {
      File(p.join(project.path, 'lib/used.dart')).writeAsStringSync('''
import 'dart:math';

/// Used.
void used() {
  final unused = max(1, 2); // ignore: unused_local_variable
  print('used');
}
''');

      final plan = await DeadCodeRemover.plan(
        project.path,
        AnalyzeFolder(project).analyze(),
      );

      final edited = plan.edited.values.single;
      expect(edited, contains('  max(1, 2);\n'));
      expect(edited, isNot(contains('ignore')));
    },
  );

  test("keeps a suppression's other codes after a kept initializer, any "
      'spacing', () async {
    File(p.join(project.path, 'lib/used.dart')).writeAsStringSync('''
import 'dart:math';

/// Used.
void used() {
  final a = max(1, 2); // ignore: unused_local_variable, no_leading_underscores_for_local_identifiers
  final b = min(1, 2); //ignore: unused_local_variable
  print('used');
}
''');

    final plan = await DeadCodeRemover.plan(
      project.path,
      AnalyzeFolder(project).analyze(),
    );

    final edited = plan.edited.values.single;
    expect(
      edited,
      contains(
        '  max(1, 2); // ignore: '
        'no_leading_underscores_for_local_identifiers\n',
      ),
    );
    expect(edited, contains('  min(1, 2);\n'));
  });

  test('removes the suppression above a dead declaration, or its unused '
      'code when the statement stays', () async {
    File(p.join(project.path, 'lib/used.dart')).writeAsStringSync('''
import 'dart:math';

/// Used.
void used() {
  // ignore: unused_local_variable
  final a = 1;
  // ignore: unused_local_variable, no_leading_underscores_for_local_identifiers
  final b = max(1, 2);
  print('used');
}
''');

    final plan = await DeadCodeRemover.plan(
      project.path,
      AnalyzeFolder(project).analyze(),
    );

    expect(
      plan.edited.values.single,
      contains(
        'void used() {\n'
        '  // ignore: no_leading_underscores_for_local_identifiers\n'
        '  max(1, 2);\n'
        "  print('used');",
      ),
    );
  });

  test("drops a line's fCheck codes above a dead declaration with its "
      'lines', () async {
    File(p.join(project.path, 'lib/used.dart')).writeAsStringSync('''
/// Used.
void used() {
  // ignore: fcheck_magic_numbers, unused_local_variable
  final a = 1;
  print('used');
}
''');

    final plan = await DeadCodeRemover.plan(
      project.path,
      AnalyzeFolder(project).analyze(),
    );

    expect(
      plan.edited.values.single,
      contains("void used() {\n  print('used');"),
    );
  });

  test(
    'keeps a comment running past a dead declaration\'s line whole',
    () async {
      File(p.join(project.path, 'lib/used.dart')).writeAsStringSync('''
/// Used.
void used() {
  final unused = 0; /* explains
     the value */
  print('used');
}
''');

      final plan = await DeadCodeRemover.plan(
        project.path,
        AnalyzeFolder(project).analyze(),
      );

      final edited = plan.edited.values.single;
      expect(edited, contains('/* explains\n     the value */'));
      expect(edited, isNot(contains('unused')));
    },
  );

  test("drops a removed declaration's suppression above, a reason after "
      'the codes included', () async {
    File(p.join(project.path, 'lib/used.dart')).writeAsStringSync('''
/// Used.
void used() {
  // ignore: avoid_print, fcheck_magic_numbers, unused_local_variable
  final a = 1;
  // ignore: unused_local_variable // kept for debugging
  final b = 2;
  print('used');
}
''');

    final plan = await DeadCodeRemover.plan(
      project.path,
      AnalyzeFolder(project).analyze(),
    );

    expect(
      plan.edited.values.single,
      contains("void used() {\n  print('used');"),
    );
  });

  test("keeps a file's fCheck opt-outs above its first declaration when "
      'that goes', () async {
    File(p.join(project.path, 'lib/used.dart')).writeAsStringSync('''
// ignore: fcheck_one_class_per_file, unused_element
class _Dead {}

/// Used.
void used() => print('used');
''');

    final plan = await DeadCodeRemover.plan(
      project.path,
      AnalyzeFolder(project).analyze(),
    );

    final edited = plan.edited.values.single;
    expect(edited, startsWith('// ignore: fcheck_one_class_per_file\n'));
    expect(edited, isNot(contains('_Dead')));
  });

  test("keeps a suppression's reason, commas and all, reading no word of "
      'it as a code', () async {
    File(p.join(project.path, 'lib/used.dart')).writeAsStringSync('''
import 'dart:math';

/// Used.
void used() {
  // ignore: unused_local_variable, no_leading_underscores_for_local_identifiers because the API, sadly, changed
  final b = max(1, 2);
  print('used');
}
''');

    final plan = await DeadCodeRemover.plan(
      project.path,
      AnalyzeFolder(project).analyze(),
    );

    expect(
      plan.edited.values.single,
      contains(
        '  // ignore: no_leading_underscores_for_local_identifiers because '
        'the API, sadly, changed\n'
        '  max(1, 2);\n',
      ),
    );
  });

  test('removes a dead declaration followed by several comments', () async {
    File(p.join(project.path, 'lib/used.dart')).writeAsStringSync('''
/// Used.
void used() {
  final unused = 0; /* legacy */ // to drop
  print('used');
}
''');

    final plan = await DeadCodeRemover.plan(
      project.path,
      AnalyzeFolder(project).analyze(),
    );

    final edited = plan.edited.values.single;
    expect(edited, isNot(contains('legacy')));
    expect(edited, contains("void used() {\n  print('used');"));
  });

  test('removes a wrapper with the target only it calls, a name used only '
      'in what goes keeping nothing', () async {
    File(p.join(project.path, 'lib', 'used.dart')).writeAsStringSync('''
import 'package:sample/target.dart' as target;

/// Used.
void used() => print('used');

/// Calls only its target.
int wrapped() => target.wrapped();
''');
    File(p.join(project.path, 'lib', 'target.dart'))
        .writeAsStringSync('int wrapped() => 1;\n\nint kept() => 2;\n');
    File(p.join(project.path, 'lib', 'main.dart')).writeAsStringSync(
      "import 'package:sample/target.dart';\n"
      "import 'package:sample/used.dart';\n\n"
      'void main() {\n  used();\n  kept();\n}\n',
    );

    final plan = await DeadCodeRemover.plan(
      project.path,
      AnalyzeFolder(project).analyze(),
    );

    expect(plan.kept, isEmpty);
    expect(
      plan.edited.map(
        (path, content) =>
            MapEntry(p.relative(path, from: project.path), content),
      ),
      {
        'lib/used.dart': '''
import 'package:sample/target.dart' as target;

/// Used.
void used() => print('used');

''',
        'lib/target.dart': '\nint kept() => 2;\n',
      },
    );
  });

  test('writes the plan once it compiles, formatted, dropping the imports '
      'the removed code alone used', () async {
    File(p.join(project.path, 'lib', 'used.dart')).writeAsStringSync('''
import 'dart:math';

/// Used.
void used() => print('used');

/// Never called.
int neverCalled() => max(1, 2);
''');
    final finder = ReferenceFinder(
      projectPath: project.path,
      dartSdkPath: () async => p.join(
        Platform.environment['FLUTTER_ROOT']!,
        'bin',
        'cache',
        'dart-sdk',
      ),
    );
    addTearDown(finder.dispose);
    const runner = ProcessRunner();
    final remover = DeadCodeRemover(
      SourceWriter(
        finder,
        const CodeFormatter(runner),
        runner,
        FlutterSdk.dartOnPath,
      ),
    );
    final plan = await DeadCodeRemover.plan(
      project.path,
      AnalyzeFolder(project).analyze(),
    );

    final changed = await remover.apply(plan);

    expect(changed.map(p.basename), contains('used.dart'));
    expect(File(p.join(project.path, 'lib', 'dead.dart')).existsSync(), false);
    expect(
      File(p.join(project.path, 'lib', 'used.dart')).readAsStringSync(),
      "/// Used.\nvoid used() => print('used');\n",
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}
