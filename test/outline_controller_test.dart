import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/line_column.dart';
import 'package:fide/models/outline_kind.dart';
import 'package:fide/models/outline_node.dart';
import 'package:fide/models/outline_scopes.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/widget_wrapper.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/outline_controller.dart';
import 'package:fide/providers/outline_providers.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/outline_parser.dart';
import 'package:fide/services/reference_finder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_code_formatter.dart';

/// Finds one consumer of everything and renames by rewriting the file.
class _FakeFinder extends ReferenceFinder {
  _FakeFinder()
    : super(
        projectPath: '',
        dartSdkPath: () async => throw const FlutterSdkNotFoundException(),
      );

  int finds = 0;

  bool fail = false;

  @override
  Future<List<SearchResult>> find({
    required String filePath,
    required int line,
    required int column,
  }) async {
    finds++;
    if (fail) throw Exception('cannot analyze');
    return [
      SearchResult(
        location: SourceLocation(filePath, line),
        lineContent: 'use',
        matchStart: 0,
        matchEnd: 1,
      ),
    ];
  }

  @override
  Future<Map<String, String>> rename({
    required String filePath,
    required int line,
    required int column,
    required String newName,
  }) async => {filePath: 'class $newName {}\n'};
}

/// Past the outline's debounce.
Future<void> _settle() => Future<void>.delayed(AppDuration.updateDebounce * 2);

void main() {
  late Directory folder;
  late String path;
  late _FakeFinder finder;
  late ProviderContainer container;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('outline_controller_');
    path = p.join(folder.path, 'a.dart');
    File(path).writeAsStringSync('class A {\n  void run() {}\n}\n');
    finder = _FakeFinder();
    container = ProviderContainer(
      overrides: [
        referenceFinderProvider.overrideWithValue(finder),
        codeFormatterProvider.overrideWithValue(const FakeCodeFormatter()),
      ],
    );
    // Keeps the auto-disposed controller alive
    container.listen(outlineControllerProvider(path), (_, _) {});
  });

  tearDown(() {
    container.dispose();
    folder.deleteSync(recursive: true);
  });

  OutlineState outline() => container.read(outlineControllerProvider(path));

  OutlineController controller() =>
      container.read(outlineControllerProvider(path).notifier);

  test('outlines the saved file, then the editor text as it changes', () async {
    expect(outline().isLoading, isTrue);
    await _settle();

    expect([for (final n in outline().nodes) n.name], ['A', 'run']);
    expect(outline().isLoading, isFalse);

    await container.read(openDocumentsProvider.notifier).open(path);
    container
        .read(openDocumentsProvider.notifier)
        .update(path, content: 'class B {}\n');
    await _settle();

    expect([for (final n in outline().nodes) n.name], ['B']);
  });

  test('a file type without an outline has no entries', () async {
    final json = p.join(folder.path, 'a.json');
    container.listen(outlineControllerProvider(json), (_, _) {});
    await _settle();

    final state = container.read(outlineControllerProvider(json));
    expect(state.nodes, isEmpty);
    expect(state.isLoading, isFalse);
  });

  test('reports a parse error and parses again on demand', () async {
    final yaml = p.join(folder.path, 'a.yaml');
    File(yaml).writeAsStringSync('a: [\n');
    container.listen(outlineControllerProvider(yaml), (_, _) {});
    await _settle();
    expect(
      container.read(outlineControllerProvider(yaml)).error,
      startsWith('Failed to parse the file'),
    );

    File(yaml).writeAsStringSync('a: 1\n');
    await container.read(outlineControllerProvider(yaml).notifier).parse();

    final state = container.read(outlineControllerProvider(yaml));
    expect(state.error, isEmpty);
    expect(state.nodes, hasLength(1));
  });

  test(
    'the cursor highlights the entry under it and counts its consumers',
    () async {
      await container.read(openDocumentsProvider.notifier).open(path);
      await _settle();

      container.read(editorCursorLineProvider.notifier).set(2);
      await _settle();

      final run = outline().nodes.last;
      expect(outline().isHighlighted(run), isTrue);
      expect(outline().isHighlighted(outline().nodes.first), isTrue);
      expect(outline().isCounted(run), isTrue);
      expect(outline().consumersOf(run), hasLength(1));
      expect(outline().consumersOf(outline().nodes.first), isNull);

      // The same entry is not looked up again
      controller().setCursorLine(2);
      expect(finder.finds, 1);

      finder.fail = true;
      controller().setCursorLine(1);
      await _settle();
      expect(outline().countedNode, isNull);
    },
  );

  test(
    'consumers are found once the cursor rests, not per line passed',
    () async {
      File(path).writeAsStringSync(
        'class A {\n  void a() {}\n  void b() {}\n  void c() {}\n}\n',
      );
      await container.read(openDocumentsProvider.notifier).open(path);
      await _settle();
      await controller().parse();
      final cursor = container.read(editorCursorLineProvider.notifier);

      for (final line in [2, 3, 4]) {
        cursor.set(line);
      }

      // Each entry is highlighted at once, its consumers are not searched yet
      expect(outline().selected?.name, 'c');
      expect(finder.finds, 0);
      await _settle();

      expect(finder.finds, 1);
      expect(outline().consumersOf(outline().selected!), hasLength(1));
    },
  );

  test('only the caret in this file\'s editor moves its outline', () async {
    final other = p.join(folder.path, 'b.dart');
    File(other).writeAsStringSync('class B {}\n');
    await container.read(openDocumentsProvider.notifier).open(other);
    await _settle();

    container.read(editorCursorLineProvider.notifier).set(2);

    expect(outline().selected, isNull);
  });

  test('the cursor moving within the same entries notifies no one', () async {
    File(path).writeAsStringSync(
      'class A {\n  void run() {\n    print(1);\n    print(2);\n  }\n}\n',
    );
    await container.read(openDocumentsProvider.notifier).open(path);
    await _settle();
    final cursor = container.read(editorCursorLineProvider.notifier)..set(2);
    var notified = 0;
    container.listen(outlineControllerProvider(path), (_, _) => notified++);

    cursor.set(3);
    cursor.set(4);
    expect(notified, 0);
    expect(outline().selected?.name, 'run');

    cursor.set(1);
    expect(notified, 1);
    expect(outline().selected?.name, 'A');
    await _settle();
  });

  test('rename rewrites the project and reports the files', () async {
    await _settle();
    await container.read(openDocumentsProvider.notifier).open(path);

    expect(controller().canRename, isTrue);
    final files = await controller().rename(outline().nodes.first, 'B');
    await _settle();

    expect(files.keys, [path]);
    expect(File(path).readAsStringSync(), 'class B {}\n');
    expect(outline().isRenaming, isFalse);
    expect([for (final n in outline().nodes) n.name], ['B']);
  });

  test('editWidget rewrites the file and returns where the widget starts '
      'now', () async {
    File(path).writeAsStringSync(
      'class A {\n  Widget build(BuildContext context) {\n'
      "    return Center(child: Text('a'));\n  }\n}\n",
    );
    await _settle();
    final text = outline().nodes.firstWhere((node) => node.name == 'Text');

    expect(controller().widgetEditorOf(text)?.canSwapWithParent, isFalse);
    final at = await controller().editWidget(
      text,
      (editor) => editor.wrap(WidgetWrapper.center),
    );
    await _settle();

    expect(
      File(path).readAsStringSync(),
      contains("return Center(child: Center(child: Text('a'),));"),
    );
    expect(at, const LineColumn(3, 26));
    expect(outline().editedWidget, isNull);
    expect(
      [for (final node in outline().nodes) node.name],
      ['A', 'build', 'Center', 'Center', 'Text'],
    );
  });

  test('editWidget writes nothing when the edit does not apply', () async {
    const content =
        'class A {\n  Widget build(BuildContext context) => Text(title);\n}\n';
    File(path).writeAsStringSync(content);
    await _settle();
    final text = outline().nodes.last;

    expect(controller().widgetEditorOf(text)?.canRemove, isFalse);
    await expectLater(
      controller().editWidget(text, (editor) => editor.remove()),
      throwsStateError,
    );
    expect(File(path).readAsStringSync(), content);
    expect(outline().isEditing, isFalse);
  });

  test('rename needs an open project', () async {
    final closed = ProviderContainer(
      overrides: [referenceFinderProvider.overrideWithValue(null)],
    );
    addTearDown(closed.dispose);
    closed.listen(outlineControllerProvider(path), (_, _) {});
    final controller = closed.read(outlineControllerProvider(path).notifier);

    expect(controller.canRename, isFalse);
    await expectLater(
      controller.rename(
        const OutlineNode(name: 'A', kind: OutlineKind.dartClass, line: 1),
        'B',
      ),
      throwsStateError,
    );
  });

  test('the parser provider is dropped once unused', () async {
    final parser = outlineParserProvider('unused.dart');
    container.listen(parser, (_, _) {}).close();
    await container.pump();

    expect(container.read(parser.exists), isFalse);
  });

  test('the parser provider picks a parser by file type', () {
    expect(
      container.read(outlineParserProvider('x.md')),
      isA<MarkdownOutlineParser>(),
    );
    expect(container.read(outlineParserProvider('x.txt')), isNull);
  });

  group('OutlineState', () {
    const a = OutlineNode(name: 'A', kind: OutlineKind.dartClass, line: 1);
    const run = OutlineNode(
      name: 'run',
      kind: OutlineKind.method,
      line: 2,
      level: 1,
    );
    const b = OutlineNode(name: 'B', kind: OutlineKind.dartClass, line: 5);

    test('is busy while it counts, renames or edits, not once counted', () {
      expect(OutlineState(nodes: [a]).isBusy, isFalse);
      expect(OutlineState(nodes: [a], countedNode: a).isBusy, isTrue);
      expect(
        OutlineState(nodes: [a], countedNode: a, consumers: []).isBusy,
        isFalse,
      );
      expect(
        OutlineState(
          nodes: [a],
          countedNode: a,
          consumers: [],
          isRenaming: true,
        ).isBusy,
        isTrue,
      );
      expect(OutlineState(nodes: [a], editedWidget: a).isBusy, isTrue);
    });

    test('selects the innermost entry under the cursor', () {
      final state = OutlineState(nodes: [a, run, b], cursorLine: 3);

      expect(state.selected, run);
      expect(OutlineState(nodes: [a, run, b]).selected, isNull);
    });

    test('highlights the widgets under the cursor but selects their '
        'function', () {
      const column = OutlineNode(
        name: 'Column',
        kind: OutlineKind.widget,
        line: 3,
        level: 2,
      );
      final state = OutlineState(nodes: [a, run, column, b], cursorLine: 3);

      expect(state.isHighlighted(column), isTrue);
      expect(state.selected, run);
    });

    test('copyWith replaces the counted entry and its consumers', () {
      final counted = OutlineState().copyWith(
        counted: (node: a),
        found: (uses: const <SearchResult>[]),
      );

      expect(counted.isCounted(a), isTrue);
      expect(counted.consumersOf(a), isEmpty);
      expect(counted.copyWith(counted: (node: null)).countedNode, isNull);
      expect(counted.copyWith(isRenaming: true).consumers, isEmpty);
    });

    test('parentOf and classOf find what an entry is nested in', () {
      final state = OutlineState(nodes: [a, run, b]);

      expect(state.parentOf(run), a);
      expect(state.parentOf(a), isNull);
      expect(state.classOf(run), a);
      expect(state.classOf(b), b);
    });

    group('shownNodes', () {
      // Two methods, each returning a widget tree
      const nodes = [
        a,
        run,
        OutlineNode(
          name: 'Column',
          kind: OutlineKind.widget,
          line: 3,
          level: 2,
        ),
        OutlineNode(name: 'Text', kind: OutlineKind.widget, line: 4, level: 3),
        OutlineNode(name: 'other', kind: OutlineKind.method, line: 6, level: 1),
        OutlineNode(name: 'Row', kind: OutlineKind.widget, line: 7, level: 2),
      ];

      /// The names shown with the cursor on [cursorLine], each with the
      /// count of widgets folded under it.
      List<(String, int)> shown(int cursorLine) => [
        for (final (:node, :foldedWidgets) in OutlineState(
          nodes: nodes,
          cursorLine: cursorLine,
        ).shownNodes)
          (node.name, foldedWidgets),
      ];

      test('folds every widget tree while the cursor is in none', () {
        expect(shown(OutlineState.noCursorLine), [
          ('A', 0),
          ('run', 2),
          ('other', 1),
        ]);
      });

      test('unfolds the widget tree of the declaration under the cursor', () {
        expect(shown(4), [
          ('A', 0),
          ('run', 0),
          ('Column', 0),
          ('Text', 0),
          ('other', 1),
        ]);
      });
    });
  });

  group('OutlineNode', () {
    const a = OutlineNode(name: 'A', kind: OutlineKind.dartClass, line: 1);
    const run = OutlineNode(
      name: 'run',
      kind: OutlineKind.method,
      line: 2,
      level: 1,
    );
    const b = OutlineNode(name: 'B', kind: OutlineKind.dartClass, line: 5);
    const outline = [a, run, b];

    test('covers spans an entry to the next one as deep or less', () {
      final scopes = OutlineScopes(outline);

      expect(scopes.covers(a, 1), isTrue);
      expect(scopes.covers(a, 4), isTrue);
      expect(scopes.covers(a, 5), isFalse);
      expect(scopes.covers(run, 3), isTrue);
      expect(scopes.covers(run, 4), isTrue);
      // The last entry runs to the end
      expect(scopes.covers(b, 100), isTrue);
      expect(scopes.covers(b, 4), isFalse);
      // An entry outside the outline covers its own line alone
      expect(OutlineScopes(const [a]).covers(b, 4), isFalse);
      expect(OutlineScopes(const [a]).covers(b, 5), isTrue);
    });

    test('covers and parentOf follow nesting, the deepest closing first', () {
      const inner = OutlineNode(
        name: 'Inner',
        kind: OutlineKind.widget,
        line: 3,
        level: 2,
      );
      const other = OutlineNode(
        name: 'other',
        kind: OutlineKind.method,
        line: 4,
        level: 1,
      );
      final scopes = OutlineScopes(const [a, run, inner, other, b]);

      // Inner and run end where other starts, A where B does
      expect(scopes.covers(inner, 3), isTrue);
      expect(scopes.covers(inner, 4), isFalse);
      expect(scopes.covers(run, 4), isFalse);
      expect(scopes.covers(other, 4), isTrue);
      expect(scopes.covers(a, 4), isTrue);
      expect(scopes.covers(a, 5), isFalse);
      expect(scopes.parentOf(inner), run);
      expect(scopes.parentOf(other), a);
      expect(scopes.parentOf(b), isNull);
    });

    test('scopes are worked out once per outline', () {
      expect(OutlineScopes.of(outline), same(OutlineScopes.of(outline)));
    });

    test(
      'isSameAs matches across re-parses, usedName drops type arguments',
      () {
        const again = OutlineNode(
          name: 'A',
          kind: OutlineKind.dartClass,
          line: 1,
        );

        expect(a.isSameAs(again), isTrue);
        expect(a.isSameAs(b), isFalse);
        expect(a.isSameAs(null), isFalse);
        expect(
          const OutlineNode(
            name: 'Box<T>',
            kind: OutlineKind.dartClass,
            line: 1,
          ).usedName,
          'Box',
        );
      },
    );
  });
}
