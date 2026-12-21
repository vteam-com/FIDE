import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/architecture_graph.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/project_node.dart';
import 'package:fide/panels/center/architecture/architecture_node.dart';
import 'package:fide/panels/left/folder_panel.dart';
import 'package:fide/panels/left/folder_layers_panel.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/architecture_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/git_file_status_provider.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widget_services/project_drop_target.dart';
import 'package:fide/widgets/filename_widget.dart';
import 'package:fide/widgets/filter_field.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

/// Folders in the project, each holding [_filesPerFolder] files.
const int _folderCount = 20;

/// Files in each folder.
const int _filesPerFolder = 50;

/// A loaded project of [_folderCount] folders of [_filesPerFolder] files.
ProjectNode _project() => ProjectNode(
  name: 'p',
  path: '/p',
  type: ProjectNodeType.directory,
  children: [
    for (var folder = 0; folder < _folderCount; folder++)
      ProjectNode(
        name: 'dir$folder',
        path: '/p/dir$folder',
        type: ProjectNodeType.directory,
        children: [
          for (var file = 0; file < _filesPerFolder; file++)
            ProjectNode(
              name: 'file${folder}_$file.dart',
              path: '/p/dir$folder/file${folder}_$file.dart',
              type: ProjectNodeType.file,
            ),
        ],
      ),
  ],
);

/// The imports between three files of [_project]: `file0_0` imports
/// `file1_0`, which imports `file2_0`.
final ArchitectureGraph _graph = () {
  const callees = {
    '/p/dir0/file0_0.dart': ['/p/dir1/file1_0.dart'],
    '/p/dir1/file1_0.dart': ['/p/dir2/file2_0.dart'],
  };
  return ArchitectureGraph(
    rootPath: '/p',
    files: const [
      '/p/dir0/file0_0.dart',
      '/p/dir1/file1_0.dart',
      '/p/dir2/file2_0.dart',
    ],
    callees: callees,
    layers: const {
      '/p/dir0/file0_0.dart': 1,
      '/p/dir1/file1_0.dart': 2,
      '/p/dir2/file2_0.dart': 3,
    },
    folderLayers: fcheck.folderLayersOf(callees),
  );
}();

/// Shows the Explorer of [_project], returning its provider container;
/// [modifiedPath] is the one file Git has changed, none by default.
Future<ProviderContainer> _pumpExplorer(
  WidgetTester tester, {
  String? modifiedPath,
}) async {
  final container = await pumpApp(
    tester,
    const FolderPanel(),
    overrides: [
      gitFileStatusProvider.overrideWith(
        (_, file) => file.path == modifiedPath
            ? GitFileStatus.modified
            : GitFileStatus.clean,
      ),
      currentProjectRootProvider.overrideWith((_) => _project()),
      projectLoadedProvider.overrideWith((_) => true),
      architectureGraphProvider.overrideWith((_) => _graph),
    ],
  );
  await tester.pump();
  return container;
}

void main() {
  testWidgets('a filter matching every file builds only the rows on screen', (
    tester,
  ) async {
    await _pumpExplorer(tester);

    await tester.enterText(
      find.descendant(
        of: find.byType(FilterField),
        matching: find.byType(TextField),
      ),
      'file',
    );
    await tester.pump();

    final built = find.byType(FileNameWidget).evaluate().length;
    expect(built, greaterThan(0));
    // A screenful of the 1,000 matching files
    expect(built, lessThan(_folderCount * _filesPerFolder ~/ 10));
    expect(find.text('dir0'), findsOneWidget);
  });

  testWidgets('a file row shows its Git status, which the tree does not '
      'hold, and opens with it', (tester) async {
    const path = '/p/dir0/file0_1.dart';
    final container = await _pumpExplorer(tester, modifiedPath: path);
    await tester.tap(find.text('dir0'));
    await tester.pump();

    expect(find.text(GitFileStatus.modified.symbol), findsOneWidget);

    await tester.tap(find.text('file0_1.dart'));
    expect(
      container.read(selectedFileProvider)?.gitStatus,
      GitFileStatus.modified,
    );
  });

  testWidgets('clicking the selected file again folds its outline, then '
      'unfolds it', (tester) async {
    final container = await _pumpExplorer(tester);
    const path = '/p/dir0/file0_0.dart';
    container
        .read(selectedFileProvider.notifier)
        .set(FileSystemItem.fromPath(path));
    // Its folder opens once the selection is followed
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('file0_0.dart'));
    expect(container.read(foldedOutlinePathProvider), path);

    await tester.tap(find.text('file0_0.dart'));
    expect(container.read(foldedOutlinePathProvider), isNull);
  });

  testWidgets('revealing a file far down scrolls its row into view', (
    tester,
  ) async {
    // Tall enough to show every closed folder at once
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = await _pumpExplorer(tester);
    const target = '/p/dir15/file15_40.dart';

    // Every folder open, the last first while each is on screen, so the
    // target is far below the screen
    for (var folder = _folderCount - 1; folder >= 0; folder--) {
      await tester.tap(find.text('dir$folder'));
      await tester.pump();
    }
    container.read(explorerRevealPathProvider.notifier).set(target);
    await tester.pumpAndSettle();

    expect(find.text('file15_40.dart'), findsOneWidget);
    final row = tester.getRect(find.text('file15_40.dart'));
    final screen = tester.getRect(find.byType(FolderPanel));
    expect(screen.contains(row.center), isTrue);
  });

  testWidgets('the Layers sub tab shows the folder layers, opened down to '
      'the open file, elbows first; revealing a file goes back to the '
      'folders', (tester) async {
    final container = await _pumpExplorer(tester);
    expect(find.byType(FolderLayersPanel), findsNothing);

    await tester.tap(find.text('Layers'));
    await tester.pumpAndSettle();
    expect(find.byType(FolderLayersPanel), findsOneWidget);
    expect(find.byIcon(Icons.subdirectory_arrow_right), findsOneWidget);
    expect(find.text('file1_0.dart'), findsNothing);

    container
        .read(selectedFileProvider.notifier)
        .set(FileSystemItem.fromPath('/p/dir1/file1_0.dart'));
    await tester.pumpAndSettle();
    expect(find.text('file1_0.dart'), findsOneWidget);

    container
        .read(explorerRevealPathProvider.notifier)
        .set('/p/dir0/file0_0.dart');
    await tester.pumpAndSettle();
    expect(find.byType(FolderLayersPanel), findsNothing);
  });

  testWidgets('the Layers sub tab shows the file layers in the Architecture '
      'view', (tester) async {
    final container = await _pumpExplorer(tester);
    await tester.tap(find.text('Layers'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byTooltip(AppStrings.showView(AppStrings.architecture)),
    );
    await tester.pump();

    expect(container.read(centerViewProvider), CenterView.architecture);
  });

  testWidgets('the Layers view glides to each file opened in the editor', (
    tester,
  ) async {
    final container = await _pumpExplorer(tester);
    await tester.tap(find.text('Layers'));
    await tester.pumpAndSettle();

    for (final file in ['file1_0.dart', 'file2_0.dart']) {
      final folder = file.substring('file'.length, file.indexOf('_'));
      container
          .read(selectedFileProvider.notifier)
          .set(FileSystemItem.fromPath('/p/dir$folder/$file'));
      await tester.pumpAndSettle();

      final box = tester.getRect(
        find.ancestor(
          of: find.text(file),
          matching: find.byType(ArchitectureNode),
        ),
      );
      final view = tester.getRect(find.byType(FolderLayersPanel));
      // Centered in the view
      expect((box.center - view.center).distance, lessThan(1));
    }
  });

  testWidgets('a row dragged onto a folder asks to move it there, imports '
      'following; dropped where it is, nothing happens', (tester) async {
    await _pumpExplorer(tester);

    /// Drags the row named [from] onto the row named [onto].
    Future<void> drag(String from, String onto) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.text(from)),
      );
      await gesture.moveBy(const Offset(0, kTouchSlop * 2));
      await gesture.moveTo(tester.getCenter(find.text(onto)));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
    }

    await drag('dir0', 'dir0');
    expect(find.text('Move dir0'), findsNothing);

    await drag('dir0', 'dir1');
    expect(find.text('Move dir0'), findsOneWidget);
    expect(
      find.textContaining('Moves dir0 into dir1; every import, export'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Move dir0'), findsNothing);
  });

  test('an entry moves into any folder but its own and its descendants', () {
    final file = ProjectNode(
      name: 'a.dart',
      path: '/p/lib/a.dart',
      type: ProjectNodeType.file,
    );
    final folder = ProjectNode(
      name: 'lib',
      path: '/p/lib',
      type: ProjectNodeType.directory,
    );

    expect(ProjectDropTarget.canMove(file, '/p/lib/widgets'), isTrue);
    expect(ProjectDropTarget.canMove(file, '/p'), isTrue);
    expect(ProjectDropTarget.canMove(file, '/p/lib'), isFalse);
    expect(ProjectDropTarget.canMove(folder, '/p/lib'), isFalse);
    expect(ProjectDropTarget.canMove(folder, '/p/lib/widgets'), isFalse);
    expect(ProjectDropTarget.canMove(folder, '/p/test'), isTrue);
  });
}
