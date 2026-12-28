import 'package:fide/constants/core_constants.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'editor_test_support.dart';
import 'fake_file_content_reader.dart';
import 'merge_conflict_test.dart' show conflictOf;

void main() {
  const path = '/project/lib/main.dart';
  final text = [
    conflictOf("import 'a.dart';\n", "import 'b.dart';\n"),
    'void main() {}\n',
    conflictOf('int one = 1;\n', 'int two = 2;\n'),
    conflictOf('int three = 3;\n', 'int four = 4;\n'),
  ].join();

  testWidgets('conflicts are stepped through and resolved in the editor', (
    tester,
  ) async {
    final container = editorContainer(
      overrides: [
        fileContentReaderProvider.overrideWithValue(
          FakeFileContentReader()..files[path] = text,
        ),
      ],
    );
    await pumpEditor(tester, container, path);

    /// The editor's text.
    String edited() => container.read(openDocumentsProvider).active!.content;

    /// Taps the button labeled [label].
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.pump();
    }

    expect(find.text('Conflict 1 of 3'), findsOneWidget);
    await tap('Merge Imports');
    expect(edited(), startsWith("import 'a.dart';\nimport 'b.dart';\nvoid"));
    expect(find.text('Merge Imports'), findsNothing);
    expect(find.text('Conflict 1 of 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Next Conflict'));
    await tester.pump();
    expect(find.text('Conflict 2 of 2'), findsOneWidget);
    await tap('Keep Theirs');
    expect(edited(), endsWith('int four = 4;\n'));

    await tap('Keep Both');
    expect(
      edited(),
      "import 'a.dart';\nimport 'b.dart';\nvoid main() {}\n"
      'int one = 1;\nint two = 2;\nint four = 4;\n',
    );
    expect(find.textContaining('Conflict 1'), findsNothing);
    expect(find.textContaining('No conflict left'), findsOneWidget);
    // Lets the message bar go
    await tester.pump(AppDuration.messageError);
    await tester.pump(AppDuration.messageError);
  });
}
