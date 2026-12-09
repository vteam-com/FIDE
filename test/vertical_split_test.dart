import 'package:fide/constants/constants.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widgets/resizable_splitter.dart';
import 'package:fide/widgets/vertical_split.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Height the split is laid out in.
const double _height = 600;

/// How far the tests drag the splitter.
const double _drag = 120;

/// Names the split under test.
const String _id = 'test';

/// Key of the top pane.
const Key _topKey = Key('top');

void main() {
  /// Pumps the split, [_height] tall, in [container].
  Future<void> pumpSplit(WidgetTester tester, ProviderContainer container) =>
      tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: SizedBox(
              height: _height,
              child: VerticalSplit(
                id: _id,
                top: SizedBox.expand(key: _topKey),
                bottom: SizedBox.expand(),
              ),
            ),
          ),
        ),
      );

  /// Height of the top pane.
  double topHeight(WidgetTester tester) =>
      tester.getSize(find.byKey(_topKey)).height;

  /// The top pane's share of the height the splitter leaves.
  const double free = _height - AppSize.splitterThickness;

  testWidgets('splits the height evenly until dragged, then keeps the drag', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpSplit(tester, container);
    expect(topHeight(tester), free * AppMetric.splitTopShare);

    await tester.drag(
      find.byType(ResizableSplitter),
      const Offset(0, _drag),
      touchSlopY: 0,
    );
    await tester.pump();
    final dragged = topHeight(tester);
    expect(dragged, greaterThan(free * AppMetric.splitTopShare));

    // Shown again, as when its tab comes back, the split stays as dragged
    await tester.pumpWidget(const SizedBox());
    await pumpSplit(tester, container);
    expect(topHeight(tester), dragged);
  });

  testWidgets('leaves each pane its least height', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(splitTopShareProvider(_id).notifier).state = 1;
    await pumpSplit(tester, container);
    expect(topHeight(tester), free - AppSize.splitPaneMinHeight);
  });
}
