import 'dart:io';

import 'package:code_forge/code_forge.dart';
import 'package:fide/providers/active_editor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'editor_test_support.dart';

void main() {
  late Directory folder;
  late ProviderContainer container;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('editor_save_');
    container = editorContainer();
  });

  tearDown(() => folder.deleteSync(recursive: true));

  /// Shows the center panel with [path] open in the editor.
  Future<void> show(WidgetTester tester, String path) =>
      pumpEditor(tester, container, path);

  /// Sends File › Save (⌘S) to the editor.
  Future<void> save(WidgetTester tester) async {
    await tester.runAsync(() => container.read(activeEditorProvider).save());
    await tester.pump();
  }

  testWidgets('Save leaves a media file it did not change alone', (
    tester,
  ) async {
    final path = '${folder.path}/logo.png';
    final bytes = [0x89, 0x50, 0x4E, 0x47, 1, 2, 3];
    File(path).writeAsBytesSync(bytes);
    await show(tester, path);

    await save(tester);

    expect(File(path).readAsBytesSync(), bytes);
  });

  testWidgets('Save writes the edited code', (tester) async {
    final path = '${folder.path}/notes.md';
    File(path).writeAsStringSync('# Title\n');
    await show(tester, path);
    tester.widget<CodeForge>(find.byType(CodeForge)).controller!.text =
        '# Title!\n';
    await tester.pump();

    await save(tester);

    expect(File(path).readAsStringSync(), '# Title!\n');
    expect(find.text('Saved notes.md'), findsOneWidget);
  });
}
