import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/hover_fill.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

void main() {
  /// Shows an entry, [selected] or not.
  Future<void> pump(WidgetTester tester, {bool selected = false}) =>
      tester.pumpWidget(
        appOf(
          Center(
            child: HoverFill(selected: selected, child: const Text('entry')),
          ),
        ),
      );

  /// The entry's fill.
  Color fillOf(WidgetTester tester) =>
      tester.widget<ColoredBox>(find.byType(ColoredBox).last).color;

  testWidgets('fills while hovered, the selected fill winning', (tester) async {
    await pump(tester);
    final context = tester.element(find.text('entry'));
    expect(fillOf(tester), Colors.transparent);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('entry')));
    await tester.pump();
    expect(fillOf(tester), AppTheme.hoverFill(context));

    await pump(tester, selected: true);
    expect(fillOf(tester), AppTheme.selectedFill(context));
  });
}
