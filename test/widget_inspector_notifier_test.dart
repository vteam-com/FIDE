import 'dart:async';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/inspector_node.dart';
import 'package:fide/models/inspector_property.dart';
import 'package:fide/models/inspector_state.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/widget_details.dart';
import 'package:fide/providers/debugger_notifier.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/providers/widget_inspector_notifier.dart';
import 'package:fide/services/widget_inspector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notifier_container.dart';
import 'open_project_helper.dart';

/// A widget inspector answering from what the test sets, recording what
/// it is asked.
class _FakeInspector implements WidgetInspector {
  final StreamController<void> _changes = StreamController<void>.broadcast();
  final StreamController<String> _selections =
      StreamController<String>.broadcast();
  final StreamController<bool> _selectModes =
      StreamController<bool>.broadcast();

  final List<String> selected = [];
  final List<bool> modes = [];
  int trees = 0;
  bool disposed = false;

  InspectorNode? root = const InspectorNode(
    id: 'root',
    type: 'RootWidget',
    children: [
      InspectorNode(
        id: 'app',
        type: 'MaterialApp',
        location: SourceLocation('/p/lib/main.dart', 5),
        children: [
          InspectorNode(
            id: 'title',
            type: 'Text',
            text: 'Hello',
            location: SourceLocation('/p/lib/home.dart', 12),
          ),
        ],
      ),
    ],
  );

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Stream<String> get selections => _selections.stream;

  @override
  Stream<bool> get selectModes => _selectModes.stream;

  /// Tells the app's widgets changed.
  void change() => _changes.add(null);

  /// Picks the widget [id] as a tap in the app does.
  void tap(String id) => _selections.add(id);

  /// Turns the select mode [on] or off as the app's own button does.
  void toggleInApp({required bool on}) => _selectModes.add(on);

  @override
  Future<WidgetDetails?> details(String id) async =>
      WidgetDetails(id: id, properties: [InspectorProperty('of', id)]);

  @override
  Future<void> dispose() async {
    disposed = true;
    await Future.wait([
      _changes.close(),
      _selections.close(),
      _selectModes.close(),
    ]);
  }

  @override
  Future<void> select(String id) async => selected.add(id);

  @override
  Future<void> setSelectMode({required bool on}) async => modes.add(on);

  @override
  Future<InspectorNode?> tree() async {
    trees++;
    return root;
  }
}

void main() {
  const platform = FlutterPlatform.macos;
  const uri = 'ws://127.0.0.1:1/ws';
  late _FakeInspector fake;
  late ProviderContainer container;
  late List<String> roots;
  final targets = settableProvider<Map<FlutterPlatform, String>>(
    (_ /*ref*/) => const {},
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    fake = _FakeInspector();
    roots = [];
    container = testContainer(
      overrides: [
        inspectorConnectorProvider.overrideWithValue((address, root) async {
          roots.add(root);
          return fake;
        }),
        debugTargetProvider.overrideWith(
          (ref, platform) => ref.watch(targets)[platform],
        ),
      ],
    );
    openProjectAt(container, '/p');
    container.listen(widgetInspectorProvider(platform), (_, _) {});
  });

  InspectorState inspector() =>
      container.read(widgetInspectorProvider(platform));

  WidgetInspectorNotifier notifier() =>
      container.read(widgetInspectorProvider(platform).notifier);

  /// Starts debugging the app, or stops it when [running] is false.
  Future<void> attach({bool running = true}) async {
    container
        .read(targets.notifier)
        .set(running ? const {platform: uri} : const {});
    await pumpEventQueue();
  }

  test('attaches to a debug app and reads its widget tree, the project '
      'its pub root', () async {
    await attach();

    expect(roots, ['/p']);
    expect(inspector().isAttached, isTrue);
    expect(inspector().isLoading, isFalse);
    expect(inspector().tree?.byId('title')?.text, 'Hello');
    expect(
      inspector().tree?.createdAt('/p/lib/home.dart', 12).single.id,
      'title',
    );
    expect(inspector().tree?.ancestorsOf('title'), ['app', 'root']);
  });

  test('an app stopped while the one before it is being closed leaves '
      'nothing attached', () async {
    for (var turns = 0; turns < 6; turns++) {
      await attach();
      container.read(targets.notifier).set(const {platform: '$uri/next'});
      container.read(debugTargetProvider(platform));
      // Each count of turns stops the app at another step of the first
      for (var turn = 0; turn < turns; turn++) {
        await Future<void>.value();
      }
      container.read(targets.notifier).set(const {});
      container.read(debugTargetProvider(platform));
      await pumpEventQueue();

      expect(inspector().isAttached, isFalse);
    }
  });

  test('picking a widget marks it in the app, reads its details and '
      'shows its line in the editor', () async {
    await attach();

    await notifier().pick('title');
    await pumpEventQueue();

    expect(fake.selected, ['title']);
    expect(inspector().selected?.type, 'Text');
    expect(inspector().details?.properties.single.value, 'title');
    expect(container.read(selectedFileProvider)?.path, '/p/lib/home.dart');
  });

  test('a widget tapped in the app is picked, its rows opened, and shown '
      'in the Run & Debug tab without marking it again', () async {
    await attach();
    notifier().toggle('app');
    expect(inspector().collapsed, {'app'});

    fake.tap('title');
    await pumpEventQueue();

    expect(inspector().selectedId, 'title');
    expect(inspector().collapsed, isEmpty);
    expect(fake.selected, isEmpty);
    expect(container.read(activeLeftPanelTabProvider), LeftPanelTab.run);
  });

  test('the caret on a line creating a widget picks it', () async {
    await attach();
    container
        .read(selectedFileProvider.notifier)
        .set(FileSystemItem.fromPath('/p/lib/main.dart'));

    container.read(editorCursorLineProvider.notifier).set(5);
    await pumpEventQueue();

    expect(inspector().selectedId, 'app');
    expect(fake.selected, ['app']);
  });

  test('the select mode follows the toggle and the app', () async {
    await attach();

    await notifier().setSelectMode(on: true);
    expect(inspector().isSelecting, isTrue);
    expect(fake.modes, [true]);

    fake.toggleInApp(on: false);
    await pumpEventQueue();
    expect(inspector().isSelecting, isFalse);
  });

  test('reads the tree again once the app changes settle, dropping a pick '
      'the tree no longer holds', () async {
    await attach();
    await notifier().pick('app');
    expect(inspector().selectedId, 'app');
    fake.root = const InspectorNode(id: 'root', type: 'RootWidget');

    fake
      ..change()
      ..change();
    await pumpEventQueue();
    expect(fake.trees, 1);
    await Future<void>.delayed(AppDuration.inspectorSettle * 2);

    expect(fake.trees, 2);
    expect(inspector().tree?.byId('app'), isNull);
    expect(inspector().selectedId, isNull);
    expect(inspector().details, isNull);
  });

  test('detaches once the app stops', () async {
    await attach();

    await attach(running: false);

    expect(inspector().isAttached, isFalse);
    expect(inspector().tree, isNull);
    expect(fake.disposed, isTrue);
  });
}
