import 'package:fide/constants/constants.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/resizable_splitter.dart';
import 'package:fide/widgets/section_header.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:fide/widgets/split_panes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Names the split under test.
const String _id = 'test';

/// Rows of a list filling its pane.
const int _rowCount = 100;

/// How far the tests drag a splitter.
const double _drag = 80;

/// Keys of the panes' content.
const Key _firstKey = Key('first');
const Key _secondKey = Key('second');

/// A pane titled [title] whose content, keyed [key], is a list longer
/// than any pane, so it fills its share.
SplitPane _longPane(String title, Key key) => SplitPane.section(
  title,
  SectionPanel(
    title: title,
    isExpanded: true,
    isScrollable: true,
    child: ListView.builder(
      key: key,
      itemCount: _rowCount,
      itemBuilder: (_ /*context*/, index) => Text('$title $index'),
    ),
  ),
);

/// A pane titled [title] with one short line, a box nested in it.
SplitPane _shortPane(String title) => SplitPane.section(
  title,
  SectionPanel(
    title: title,
    isExpanded: true,
    child: const SectionPanel(title: 'Nested', child: Text('inside')),
  ),
);

void main() {
  /// Pumps [panes] in [container], the whole test window tall.
  Future<void> pumpPanes(
    WidgetTester tester,
    ProviderContainer container,
    List<SplitPane> panes,
  ) => tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        home: Scaffold(
          body: SplitPanes(id: _id, panes: panes),
        ),
      ),
    ),
  );

  /// Height of the content keyed [key].
  double heightOf(WidgetTester tester, Key key) =>
      tester.getSize(find.byKey(key)).height;

  late ProviderContainer container;
  setUp(() => container = ProviderContainer());
  tearDown(() => container.dispose());

  testWidgets('open panes share the height evenly, a drag moves the share '
      'and keeps it', (tester) async {
    final panes = [_longPane('A', _firstKey), _longPane('B', _secondKey)];
    await pumpPanes(tester, container, panes);
    final first = heightOf(tester, _firstKey);
    expect(first, heightOf(tester, _secondKey));

    await tester.drag(
      find.byType(ResizableSplitter),
      const Offset(0, _drag),
      touchSlopY: 0,
    );
    await tester.pump();
    final dragged = heightOf(tester, _firstKey);
    expect(dragged, greaterThan(first));

    // Shown again, as when its tab comes back, the split stays as dragged
    await tester.pumpWidget(const SizedBox());
    await pumpPanes(tester, container, panes);
    expect(heightOf(tester, _firstKey), dragged);
  });

  testWidgets('a splitter beside a short pane drags, the pane keeping its '
      'height as dragged', (tester) async {
    await pumpPanes(tester, container, [
      _shortPane('A'),
      _shortPane('B'),
      _longPane('C', _secondKey),
    ]);
    final splitters = find.byType(ResizableSplitter);
    final before = tester.getTopLeft(splitters.first).dy;

    // Between two short panes
    await tester.drag(splitters.first, const Offset(0, _drag), touchSlopY: 0);
    await tester.pump();
    final moved = tester.getTopLeft(splitters.first).dy;
    expect(moved, moreOrLessEquals(before + _drag));

    // Beside the long pane, the short one above it growing
    final list = heightOf(tester, _secondKey);
    await tester.drag(splitters.last, const Offset(0, _drag), touchSlopY: 0);
    await tester.pump();
    expect(heightOf(tester, _secondKey), moreOrLessEquals(list - _drag));
    expect(tester.getTopLeft(splitters.first).dy, moreOrLessEquals(moved));
  });

  testWidgets('a collapsed pane folds to its header, the other taking the '
      'room', (tester) async {
    await pumpPanes(tester, container, [
      _longPane('A', _firstKey),
      _longPane('B', _secondKey),
    ]);
    final shared = heightOf(tester, _secondKey);

    await tester.tap(find.text('A'));
    await tester.pump();
    expect(find.byKey(_firstKey), findsNothing);
    expect(heightOf(tester, _secondKey), greaterThan(shared));
    // Folded, the pane can't be dragged
    final before = heightOf(tester, _secondKey);
    await tester.drag(
      find.byType(ResizableSplitter),
      const Offset(0, _drag),
      touchSlopY: 0,
    );
    await tester.pump();
    expect(heightOf(tester, _secondKey), before);
  });

  testWidgets('a short pane takes its height, not its share, and is the '
      'pane, not a box, its nested sections boxes', (tester) async {
    await pumpPanes(tester, container, [
      _shortPane('A'),
      _longPane('B', _secondKey),
    ]);
    final window = tester.getSize(find.byType(SplitPanes)).height;
    expect(
      heightOf(tester, _secondKey),
      greaterThan((window - AppSize.splitterThickness) / 2),
    );
    // Only the nested section draws a box
    expect(find.byType(OutlinedSurface), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Nested'),
        matching: find.byType(OutlinedSurface),
      ),
      findsOneWidget,
    );
    expect(container.read(splitWeightsProvider(_id)), isEmpty);
  });

  testWidgets('a folded bottom pane gives its room to a short pane above, '
      'sitting at the bottom, and stays folded', (tester) async {
    final panes = [_shortPane('A'), _longPane('B', _secondKey)];
    await pumpPanes(tester, container, panes);
    final window = tester.getRect(find.byType(SplitPanes));

    await tester.tap(find.text('B'));
    await tester.pump();
    expect(find.byKey(_secondKey), findsNothing);
    // B's header sits at the bottom, the short pane above filling the rest
    final header = tester.getRect(find.byType(SectionHeader).last);
    expect(header.bottom, window.bottom);
    expect(container.read(splitFoldsProvider(_id)), {'B'});

    await tester.pumpWidget(const SizedBox());
    await pumpPanes(tester, container, panes);
    expect(find.byKey(_secondKey), findsNothing);
  });

  testWidgets('a plain pane keeps its sections boxes and can\'t fold', (
    tester,
  ) async {
    await pumpPanes(tester, container, [
      const SplitPane(
        'plain',
        SectionPanel(title: 'Boxed', isExpanded: true, child: Text('in')),
      ),
      _longPane('B', _secondKey),
    ]);
    expect(
      find.ancestor(
        of: find.text('Boxed'),
        matching: find.byType(OutlinedSurface),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Boxed'));
    await tester.pump();
    expect(container.read(splitFoldsProvider(_id)), isEmpty);
  });
}
