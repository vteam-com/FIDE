import 'package:fide/widgets/panel_tabs.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test_support.dart';

void main() {
  testWidgets('reports a tap on the selected tab as a reselect', (
    tester,
  ) async {
    final controller = TabController(length: 2, vsync: const TestVSync());
    addTearDown(controller.dispose);
    var reselects = 0;
    await pumpApp(
      tester,
      PanelTabs(
        controller: controller,
        onReselect: () => reselects++,
        tabs: const [
          Tab(text: 'A'),
          Tab(text: 'B'),
        ],
        children: const [Text('a'), Text('b')],
      ),
    );

    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(controller.index, 1);
    expect(reselects, 0);

    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(reselects, 1);
  });
}
