import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/project_node.dart';
import 'package:fide/panels/left/shared_panel_utils.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory folder;
  setUp(() {
    folder = Directory.systemTemp.createTempSync('fide_file_operations_');
    File(p.join(folder.path, 'old.dart')).createSync();
    File(p.join(folder.path, 'taken.dart')).createSync();
  });
  tearDown(() => folder.deleteSync(recursive: true));

  /// Renames `old.dart` to [newName] through the tree's Rename, recording
  /// each rename asked and each refresh.
  Future<(List<String>, int)> renameTo(
    WidgetTester tester,
    String newName,
  ) async {
    final renamed = <String>[];
    var refreshes = 0;
    final operations = FileOperations(const FileEntryService(), (
      from,
      to, {
      required isDirectory,
    }) async {
      renamed.add(p.basename(to));
      return {to: ''};
    });
    final node = ProjectNode(
      name: 'old.dart',
      path: p.join(folder.path, 'old.dart'),
      type: ProjectNodeType.file,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  operations.renameFile(context, node, () => refreshes++),
              child: const Text('Go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();
    expect(find.text('Rename old.dart'), findsOneWidget);
    expect(find.text(AppStrings.newName), findsOneWidget);
    await tester.enterText(find.byType(TextField), newName);
    await tester.tap(find.text(AppStrings.renameAction));
    await tester.pumpAndSettle();
    return (renamed, refreshes);
  }

  testWidgets('renames a file through the shared Rename prompt, then '
      'refreshes the tree and says so', (tester) async {
    final (renamed, refreshes) = await renameTo(tester, 'new.dart');

    expect(renamed, ['new.dart']);
    expect(refreshes, 1);
    expect(find.text('Renamed old.dart to new.dart'), findsOneWidget);
  });

  testWidgets('refuses a name already taken, saying why in plain words', (
    tester,
  ) async {
    final (renamed, refreshes) = await renameTo(tester, 'taken.dart');

    expect(renamed, isEmpty);
    expect(refreshes, 0);
    expect(
      find.text(
        'Failed to rename: A file or folder with this name already exists',
      ),
      findsOneWidget,
    );
  });
}
