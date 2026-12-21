import 'dart:io';

import 'package:fcheck/fcheck.dart';
import 'package:fide/models/class_split_result.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/class_splitter.dart';
import 'package:fide/services/quick_fix_handler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'class_split_test_support.dart';
import 'test_files.dart';

/// Moves `Circle` out of `shapes.dart`, refusing any other file.
ClassSplitResult _circleOutOfShapes(String filePath) {
  if (p.basename(filePath) != 'shapes.dart') {
    throw const ClassSplitException('it is tangled');
  }
  final circle = p.join(p.dirname(filePath), 'circle.dart');
  return ClassSplitResult(
    files: {filePath: 'class Shapes {}\n', circle: 'class Circle {}\n'},
    createdFiles: [circle],
  );
}

/// Plans the file at [filePath] as `Shapes` alone.
ClassSplitResult _shapesKept(String filePath) => ClassSplitResult(
  files: {filePath: 'class Shapes {}\n'},
  createdFiles: const [],
);

void main() {
  final project = useTempDir('fide_split_classes_');

  setUp(() {
    for (final MapEntry(key: path, value: content) in {
      'pubspec.yaml': 'name: sample\n',
      'lib/shapes.dart': 'class Shapes {}\n\nclass Circle {}\n',
      'lib/menu.dart': 'class Menu {}\n\nclass Item {}\n',
      'lib/single.dart': 'class Single {}\n',
      'lib/legacy.dart':
          '// ignore: fcheck_one_class_per_file\n'
          'class Legacy {}\n\nclass Old {}\n',
    }.entries) {
      writeFile(p.join(project().path, path), content);
    }
  });

  test('splits each file breaking the rule, not one opting out, writing '
      'it, and says which it left and why', () async {
    final splitter = FakeSplitter(_circleOutOfShapes);
    String? asked;

    final outcome = await SplitClassesHandler(diskSplitWriter(splitter)).run(
      QuickFixRequest(
        projectPath: project().path,
        analyze: () async => AnalyzeFolder(project()).analyze(),
        confirm: (message) async {
          asked = message;
          return true;
        },
      ),
    );

    expect(
      splitter.plannedNames,
      unorderedEquals(['shapes.dart', 'menu.dart']),
    );
    expect(asked, startsWith('Split 2 files declaring more than one public'));
    expect(outcome!.summary, 'Split 1 file; left menu.dart: it is tangled');
    expect(
      File(p.join(project().path, 'lib', 'circle.dart')).readAsStringSync(),
      'class Circle {}\n',
    );
    expect(
      outcome.changedFiles.map(p.basename),
      unorderedEquals(['shapes.dart', 'circle.dart']),
    );
  });

  test('reports each file as a step, and stops on Cancel before writing '
      'the file it was planning', () async {
    final cancel = AiCancelToken();
    final splitter = FakeSplitter(_shapesKept, cancel: cancel);
    final steps = <String>[];

    final outcome = await SplitClassesHandler(diskSplitWriter(splitter)).run(
      QuickFixRequest(
        projectPath: project().path,
        analyze: () async => AnalyzeFolder(project()).analyze(),
        confirm: (_) async => true,
        onProgress: steps.add,
        cancel: cancel,
      ),
    );

    expect(splitter.plannedNames, hasLength(1));
    expect(steps.single, startsWith('Splitting '));
    expect(steps.single, endsWith(' (1 of 2)…'));
    expect(outcome!.summary, 'Cancelled; Split 0 files');
    expect(outcome.changedFiles, isEmpty);
    // The file planned while cancelling keeps its classes
    expect(
      File(p.join(project().path, 'lib', splitter.plannedNames.single))
          .readAsStringSync(),
      isNot('class Shapes {}\n'),
    );
  });
}
