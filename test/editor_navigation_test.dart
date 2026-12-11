import 'package:fide/models/file_system_item.dart';
import 'package:fide/providers/active_editor.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  /// A [WidgetRef] of [container], from a widget built in it.
  Future<WidgetRef> refOf(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    late WidgetRef widgetRef;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (_, ref, _) {
            widgetRef = ref;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return widgetRef;
  }

  testWidgets('opening the active file from a center view shows it, and '
      'remembers the view to go back to', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ref = await refOf(tester, container);
    container
        .read(selectedFileProvider.notifier)
        .set(FileSystemItem.fromPath('/p/lib/a.dart'));
    container.read(centerViewProvider.notifier).set(CenterView.overview);

    openFile(ref.read, '/p/lib/a.dart');

    expect(container.read(centerViewProvider), isNull);
    expect(container.read(centerViewOpenedFileProvider), (
      view: CenterView.overview,
      path: '/p/lib/a.dart',
    ));
    expect(container.read(selectedFileProvider)?.path, '/p/lib/a.dart');
  });

  testWidgets('opening a changed file asks for its diff, shown once the '
      'editor loads it', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ref = await refOf(tester, container);
    final editor = container.read(activeEditorProvider);

    openFileDiff(
      ref.read,
      FileSystemItem.fromPath(
        '/p/lib/a.dart',
        gitStatus: GitFileStatus.modified,
      ),
    );

    expect(container.read(selectedFileProvider)?.path, '/p/lib/a.dart');
    expect(editor.takeDiffRequest('/p/lib/b.dart'), isFalse);
    openFileDiff(ref.read, FileSystemItem.fromPath('/p/lib/a.dart'));
    expect(editor.takeDiffRequest('/p/lib/a.dart'), isTrue);
    expect(editor.takeDiffRequest('/p/lib/a.dart'), isFalse);
  });

  testWidgets('opening a file with no diff to show asks for none', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ref = await refOf(tester, container);
    final editor = container.read(activeEditorProvider);

    openFileDiff(
      ref.read,
      FileSystemItem.fromPath(
        '/p/lib/gone.dart',
        gitStatus: GitFileStatus.deleted,
      ),
    );
    expect(container.read(selectedFileProvider)?.path, '/p/lib/gone.dart');
    expect(editor.takeDiffRequest('/p/lib/gone.dart'), isFalse);

    openFileDiff(
      ref.read,
      FileSystemItem.fromPath('/p/new/', isDirectory: true),
    );
    expect(editor.takeDiffRequest('/p/new/'), isFalse);
  });
}
