import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/architecture_focus.dart';
import 'package:fide/models/architecture_graph.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/panels/center/architecture/architecture_edge_painter.dart';
import 'package:fide/panels/center/architecture/architecture_edge_paths.dart';
import 'package:fide/panels/center/architecture/architecture_node.dart';
import 'package:fide/panels/center/architecture/architecture_panel.dart';
import 'package:fide/panels/right/architecture_info_section.dart';
import 'package:fide/panels/right/info_panel.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/architecture_edge_style_notifier.dart';
import 'package:fide/providers/architecture_orientation_notifier.dart';
import 'package:fide/providers/architecture_providers.dart';
import 'package:fide/providers/architecture_selection_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/right_panel_tab.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:fide/widget_services/project_refresh_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'paint_layer_support.dart';
import 'widget_test_support.dart';

/// `main` importing `home`, which imports `model`, in layers 1 to 3.
final _layout = ArchitectureLayout(
  ArchitectureGraph(
    rootPath: '/p',
    files: ['/p/lib/main.dart', '/p/lib/ui/home.dart', '/p/lib/model.dart'],
    callees: {
      '/p/lib/main.dart': ['/p/lib/ui/home.dart'],
      '/p/lib/ui/home.dart': ['/p/lib/model.dart'],
    },
    layers: {
      '/p/lib/main.dart': 1,
      '/p/lib/ui/home.dart': 2,
      '/p/lib/model.dart': 3,
    },
  ),
);

/// A window holding the view and the Info tab beside it.
const Size _wideWindow = Size(1600, 900);

void main() {
  /// Shows the Architecture view of [layout]; returns its provider scope.
  Future<ProviderContainer> pumpPanel(
    WidgetTester tester, {
    ArchitectureLayout? layout,
    bool withInfo = false,
  }) async {
    final shown = layout ?? _layout;
    final container = ProviderContainer(
      overrides: [
        architectureLayoutProvider.overrideWith((_) => shown),
        architectureGraphProvider.overrideWith((_) => shown.graph),
      ],
    );
    addTearDown(container.dispose);
    container.read(centerViewProvider.notifier).set(CenterView.architecture);
    // The Info tab beside the view, each as wide as the view alone
    if (withInfo) {
      await tester.binding.setSurfaceSize(_wideWindow);
      addTearDown(() => tester.binding.setSurfaceSize(null));
    }
    await pumpApp(
      tester,
      withInfo
          ? const Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: ArchitecturePanel()),
                Expanded(child: InfoPanel()),
              ],
            )
          : const ArchitecturePanel(),
      container: container,
      theme: AppTheme.lightTheme,
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('lists every file under its layer', (tester) async {
    await pumpPanel(tester);

    expect(find.textContaining('Layer 1'), findsOneWidget);
    expect(find.textContaining('Layer 3'), findsOneWidget);
    expect(find.text('home.dart'), findsOneWidget);
    expect(find.textContaining('2 imports'), findsOneWidget);
  });

  testWidgets('its Refresh checks the project again, as the project '
      "header's does", (tester) async {
    await pumpPanel(tester);

    expect(find.byType(ProjectRefreshButton), findsOneWidget);
  });

  testWidgets('selecting a file shows the Info tab listing its imports and '
      'importers, each picked in the graph from there', (tester) async {
    final container = await pumpPanel(tester, withInfo: true);
    expect(find.text('Imports'), findsNothing);

    await tester.tap(find.text('home.dart'));
    await tester.pumpAndSettle();

    expect(container.read(activeRightPanelTabProvider), RightPanelTab.info);
    expect(container.read(detailedFilePathProvider), '/p/lib/ui/home.dart');
    expect(find.text('Imports'), findsOneWidget);
    expect(find.text('Imported by'), findsOneWidget);
    // The graph's box and the Info tab's row of each related file
    expect(find.text('model.dart'), findsNWidgets(2));
    expect(find.text('main.dart'), findsNWidgets(2));

    await tester.tap(find.text('model.dart').last);
    await tester.pumpAndSettle();
    expect(container.read(architectureSelectionProvider), '/p/lib/model.dart');
    expect(container.read(architectureRevealProvider), isNull);

    await tester.tap(
      find
          .descendant(
            of: find.byType(ArchitectureInfoSection),
            matching: find.byTooltip(AppStrings.close),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(container.read(architectureSelectionProvider), isNull);
    expect(find.text('Imports'), findsNothing);
  });

  testWidgets('opening a file leaves the view, remembering it for the close', (
    tester,
  ) async {
    final container = await pumpPanel(tester, withInfo: true);

    await tester.tap(find.text('home.dart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open in FIDE'));
    await tester.pumpAndSettle();

    expect(container.read(selectedFileProvider)?.path, '/p/lib/ui/home.dart');
    expect(container.read(centerViewProvider), isNull);
    expect(container.read(centerViewOpenedFileProvider), (
      view: CenterView.architecture,
      path: '/p/lib/ui/home.dart',
    ));
  });

  testWidgets('the arrangement buttons pick file or folder layers', (
    tester,
  ) async {
    final container = await pumpPanel(tester);
    expect(
      container.read(architectureOrientationProvider),
      ArchitectureOrientation.topDown,
    );

    await tester.tap(find.byIcon(Icons.view_week_outlined));
    await tester.pumpAndSettle();
    expect(
      container.read(architectureOrientationProvider),
      ArchitectureOrientation.leftToRight,
    );

    await tester.tap(find.byIcon(Icons.folder_outlined));
    await tester.pumpAndSettle();
    expect(
      container.read(architectureOrientationProvider),
      ArchitectureOrientation.folders,
    );
  });

  group('folder layers', () {
    const callees = {
      '/p/lib/main.dart': ['/p/lib/ui/home.dart'],
      '/p/lib/ui/home.dart': ['/p/lib/model.dart'],
    };
    final folders = ArchitectureLayout(
      ArchitectureGraph(
        rootPath: '/p',
        files: ['/p/lib/main.dart', '/p/lib/ui/home.dart', '/p/lib/model.dart'],
        callees: callees,
        layers: {
          '/p/lib/main.dart': 1,
          '/p/lib/ui/home.dart': 2,
          '/p/lib/model.dart': 3,
        },
        folderLayers: fcheck.folderLayersOf(callees),
      ),
      orientation: ArchitectureOrientation.folders,
    );

    test('roll a file\'s imports up to the closed folders hiding them', () {
      final open = ArchitectureLayout(
        folders.graph,
        orientation: ArchitectureOrientation.folders,
        expanded: {'.', 'ui'},
      );
      // main imports home, home imports model: both hidden in a closed
      // `...` folder
      expect(open.nodes.keys, ['/p/lib/ui/home.dart']);
      final loose = open.folders.firstWhere((folder) => folder.path == '...');

      final edges = ArchitectureEdgePaths.of(open)
          .focusedOn('/p/lib/ui/home.dart');

      expect(edges.map((edge) => edge.role), [
        ArchitectureRole.callee,
        ArchitectureRole.caller,
      ]);
      for (final edge in edges) {
        final bounds = edge.path.getBounds();
        expect(bounds.top, lessThanOrEqualTo(loose.header.center.dy));
        expect(bounds.right, greaterThan(open.folders.first.rect.right));
      }
      // Drawn thicker, focused edges keep a visible gap between lanes
      final [first, second] = [
        for (final edge in edges) edge.path.getBounds().right,
      ]..sort();
      expect(second - first, ArchitectureLayout.focusedLaneGap);
      // Without a box, a file has no edges in focus
      expect(
        ArchitectureEdgePaths.of(open).focusedOn('/p/lib/main.dart'),
        isEmpty,
      );
    });

    testWidgets('open the top folder alone; a folder opens when tapped', (
      tester,
    ) async {
      await pumpPanel(tester, layout: folders);

      expect(find.text('lib', findRichText: true), findsOneWidget);
      expect(find.text('lib/ui', findRichText: true), findsOneWidget);
      expect(find.text('home.dart'), findsNothing);

      await tester.tap(find.text('lib/ui', findRichText: true));
      await tester.pumpAndSettle();
      expect(find.text('home.dart'), findsOneWidget);

      await tester.tap(find.text('lib/ui', findRichText: true));
      await tester.pumpAndSettle();
      expect(find.text('home.dart'), findsNothing);
    });

    testWidgets("hovering a folder highlights the folder's dependencies", (
      tester,
    ) async {
      await pumpPanel(tester, layout: folders);
      final highlighted = find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            widget.painter is ArchitectureEdgePainter &&
            (widget.painter! as ArchitectureEdgePainter).folder == 'ui',
      );
      expect(highlighted, findsNothing);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      bool restingShown() => tester
          .widgetList<Visibility>(find.byType(Visibility))
          .every((visibility) => visibility.visible);
      expect(restingShown(), isTrue);

      await mouse.moveTo(
        tester.getCenter(find.text('lib/ui', findRichText: true)),
      );
      await tester.pump();
      expect(highlighted, findsOneWidget);
      // Only the hovered folder's edges show
      expect(restingShown(), isFalse);

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(highlighted, findsNothing);
      expect(restingShown(), isTrue);
    });

    test("keep room on the right for a hovered file's edges", () {
      // hub imports one file in each of six folders, all closed
      const targets = [
        '/p/lib/a/one.dart',
        '/p/lib/b/two.dart',
        '/p/lib/c/three.dart',
        '/p/lib/d/four.dart',
        '/p/lib/e/five.dart',
        '/p/lib/f/six.dart',
      ];
      const hub = '/p/lib/hub.dart';
      const callees = {hub: targets};
      final files = [hub, ...targets];
      final graph = ArchitectureGraph(
        rootPath: '/p',
        files: files,
        callees: callees,
        layers: {for (final file in files) file: file == hub ? 1 : 2},
        folderLayers: fcheck.folderLayersOf(callees),
      );
      final layout = ArchitectureLayout(
        graph,
        orientation: ArchitectureOrientation.folders,
        expanded: {...?graph.foldersHolding[hub]},
      );
      expect(layout.nodes.keys, contains(hub));

      final edges = ArchitectureEdgePaths.of(layout).focusedOn(hub);

      expect(edges, hasLength(targets.length));
      // No edge runs past the canvas, which clips what does
      for (final edge in edges) {
        expect(edge.path.getBounds().right, lessThan(layout.size.width));
      }
    });

    testWidgets('offer elbow or curved edges, in the folder layers only', (
      tester,
    ) async {
      final container = await pumpPanel(tester, layout: folders);
      expect(find.byIcon(Icons.gesture), findsOneWidget);

      await tester.tap(find.byIcon(Icons.gesture));
      await tester.pumpAndSettle();
      expect(
        container.read(architectureEdgeStyleProvider),
        ArchitectureEdgeStyle.curves,
      );

      await pumpPanel(tester);
      expect(find.byIcon(Icons.gesture), findsNothing);
    });

    testWidgets('open the folders holding the files Find File matches', (
      tester,
    ) async {
      await pumpPanel(tester, layout: folders);

      await tester.enterText(find.byType(TextField), 'home');
      await tester.pumpAndSettle();

      expect(find.text('home.dart'), findsOneWidget);
    });
  });

  for (final width in [1600.0, 600.0]) {
    testWidgets('the toolbar ends with Close at the right edge, $width wide', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpPanel(tester);

      final close = tester.getRect(find.byTooltip('Close'));
      expect(close.right, width);
      // Nothing overflows: the counts and the Find File box give way
      expect(tester.takeException(), isNull);
    });
  }

  group('performance', () {
    /// [_layout] with `util`, which nothing imports, beside `model`.
    final layout = ArchitectureLayout(
      ArchitectureGraph(
        rootPath: '/p',
        files: [
          '/p/lib/main.dart',
          '/p/lib/ui/home.dart',
          '/p/lib/model.dart',
          '/p/lib/util.dart',
        ],
        callees: {
          '/p/lib/main.dart': ['/p/lib/ui/home.dart'],
          '/p/lib/ui/home.dart': ['/p/lib/model.dart'],
        },
        layers: {
          '/p/lib/main.dart': 1,
          '/p/lib/ui/home.dart': 2,
          '/p/lib/model.dart': 3,
          '/p/lib/util.dart': 3,
        },
      ),
    );

    /// The box of the file named [name].
    ArchitectureNode node(WidgetTester tester, String name) => tester.widget(
      find.ancestor(
        of: find.text(name),
        matching: find.byType(ArchitectureNode),
      ),
    );

    testWidgets('hovering a file rebuilds neither the toolbar nor the boxes '
        'whose look stays the same', (tester) async {
      await pumpPanel(tester, layout: layout);
      // The title, its counts after it
      final titleFinder = find.textContaining(RegExp('^Architecture '));
      final title = tester.widget(titleFinder);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);

      await mouse.moveTo(tester.getCenter(find.text('home.dart')));
      await tester.pump();
      final util = node(tester, 'util.dart');
      final home = node(tester, 'home.dart');
      expect(util.role, ArchitectureRole.dimmed);
      expect(home.role, ArchitectureRole.focused);

      // Straight from one file to the next, through no focus in between
      await mouse.moveTo(tester.getCenter(find.text('model.dart')));
      await tester.pump();

      expect(tester.widget(titleFinder), same(title));
      expect(node(tester, 'util.dart'), same(util));
      expect(node(tester, 'home.dart'), isNot(same(home)));
      expect(node(tester, 'home.dart').role, ArchitectureRole.caller);
      expect(node(tester, 'model.dart').role, ArchitectureRole.focused);
      // Dimmed under a veil, without a layer per box
      expect(
        find.descendant(
          of: find.byType(ArchitectureNode),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
    });

    testWidgets('panning moves the painted imports without painting them', (
      tester,
    ) async {
      await pumpPanel(tester, layout: layout);
      final edges = find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is ArchitectureEdgePainter,
      );
      expect(edges, findsNWidgets(2));
      final before = [
        for (final element in edges.evaluate())
          paintedLayers(tester, find.byElementPredicate((e) => e == element)),
      ];
      final paths = ArchitectureEdgePaths.of(layout);
      final home = tester.getCenter(find.text('home.dart'));

      await tester.dragFrom(
        tester.getTopLeft(find.byType(InteractiveViewer)) + const Offset(5, 5),
        const Offset(60, 40),
      );
      await tester.pump();

      expect(tester.getCenter(find.text('home.dart')), isNot(home));
      final after = [
        for (final element in edges.evaluate())
          paintedLayers(tester, find.byElementPredicate((e) => e == element)),
      ];
      for (final (index, layers) in after.indexed) {
        expect(layers, samePaintedLayers(before[index]));
      }
      expect(ArchitectureEdgePaths.of(layout), same(paths));
      expect(paths.all, hasLength(2));
      expect(paths.touching('/p/lib/ui/home.dart'), hasLength(2));
    });
  });
}
