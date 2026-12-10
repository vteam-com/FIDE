import 'dart:io';

import 'package:fide/models/open_documents.dart';
import 'package:fide/providers/analyzer_fix_controller.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/planned_edits.dart';
import 'package:fide/providers/project_editor.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/coverage_ignorer.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/spelling_fixer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';

void main() {
  late Directory project;
  late OpenDocumentsNotifier documents;
  late OpenDocuments current;
  late PlannedEdits edits;
  late String path;

  setUp(() async {
    project = Directory.systemTemp.createTempSync('fide_planned_');
    path = p.join(project.path, 'lib', 'a.dart');
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync('bool isAvaiable = true;\n');
    documents = OpenDocumentsNotifier(reader: const FileContentReader())
      ..addListener((state) => current = state);
    edits = PlannedEdits(
      ProjectEditor(
        documents: documents,
        reader: const FileContentReader(),
      ).applyEdits,
    );
    await documents.open(path);
    // Typed but not saved
    documents.update(
      path,
      content: 'bool isAvaiable = true;\nint typed = 1;\n',
      isDirty: true,
    );
  });
  tearDown(() => project.deleteSync(recursive: true));

  test('Fix Word keeps the unsaved edits of an open file', () async {
    final outcome = await edits.apply(
      () => const SpellingFixer(
        reader: diskReader,
        config: diskConfig,
      ).plan(project.path, 'avaiable', 'available'),
      done: (written) => 'Fixed ${written.length}',
    );

    expect(outcome.succeeded, isTrue);
    const fixed = 'bool isAvailable = true;\nint typed = 1;\n';
    expect(File(path).readAsStringSync(), fixed);
    expect(current.active!.content, fixed);
    expect(current.active!.isDirty, isFalse);
  });

  test('Ignore in Coverage keeps the unsaved edits of an open file', () async {
    final outcome = await edits.apply(
      () =>
          const CoverageIgnorer(reader: diskReader)
              .plan([(path: path, line: 2)]),
      done: (_) => 'Ignored',
    );

    expect(outcome.succeeded, isTrue);
    final text = File(path).readAsStringSync();
    expect(text, startsWith('bool isAvaiable = true;\n'));
    expect(text, contains('${CoverageIgnorer.startComment}\nint typed = 1;'));
    expect(current.active!.content, text);
  });

  test('a task cancelled while planning writes nothing', () async {
    final task = BlockingTask('Planning…')..cancel();
    addTearDown(task.dispose);

    final outcome = await edits.apply(
      task: task,
      () => const SpellingFixer(
        reader: diskReader,
        config: diskConfig,
      ).plan(project.path, 'avaiable', 'available'),
      done: (_) => 'Fixed',
    );

    expect(outcome.message, AnalyzerFixController.cancelledMessage);
    // The unsaved edits were saved, but no fix was written
    expect(
      File(path).readAsStringSync(),
      'bool isAvaiable = true;\nint typed = 1;\n',
    );
  });

  test('a plan with nothing to change says so', () async {
    final outcome = await edits.apply(
      () async => const {},
      done: (_) => 'Fixed',
    );

    expect(outcome.succeeded, isFalse);
    expect(outcome.message, PlannedEdits.nothingChanged);
  });
}
