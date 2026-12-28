import 'package:fide/widgets/line_blocks_selection_delegate.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

void main() {
  testWidgets('copies a selection across paragraphs line by line', (
    tester,
  ) async {
    final delegate = LineBlocksSelectionDelegate();
    addTearDown(delegate.dispose);
    final copied = recordClipboard(tester);
    await pumpApp(
      tester,
      SelectionArea(
        child: SelectionContainer(
          delegate: delegate,
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text('one\ntwo'), Text('three')],
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getTopLeft(find.text('one\ntwo')),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await gesture.moveTo(tester.getBottomRight(find.text('three')));
    await gesture.up();
    await tester.pump();
    Actions.invoke(
      tester.element(find.text('three')),
      CopySelectionTextIntent.copy,
    );
    await tester.pump();

    expect(copied.single, 'one\ntwo\nthree');
  });
}
