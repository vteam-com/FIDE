import 'package:fide/widgets/clickable.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

void main() {
  const label = 'target';

  /// Pumps a target recording its calls, opening when [opens], focused
  /// with Tab; returns the calls.
  Future<List<String>> pumpFocused(
    WidgetTester tester, {
    required bool opens,
  }) async {
    final calls = <String>[];
    await pumpApp(
      tester,
      Clickable(
        onTap: () => calls.add('select'),
        onDoubleTap: opens ? () => calls.add('open') : null,
        child: const Text(label),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    return calls;
  }

  testWidgets('Space selects and Enter opens the focused target', (
    tester,
  ) async {
    final calls = await pumpFocused(tester, opens: true);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(calls, ['select']);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, ['select', 'select', 'open']);
  });

  testWidgets('Enter clicks a target that does not open', (tester) async {
    final calls = await pumpFocused(tester, opens: false);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, ['select']);
  });

  testWidgets('the focused target is outlined', (tester) async {
    await pumpFocused(tester, opens: false);
    final box = tester.widget<DecoratedBox>(
      find
          .ancestor(of: find.text(label), matching: find.byType(DecoratedBox))
          .first,
    );
    expect((box.decoration as BoxDecoration).border, isNotNull);
  });

  testWidgets('a screen reader reads a button to press', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpFocused(tester, opens: false);
    expect(
      tester.getSemantics(find.text(label)),
      isSemantics(
        label: label,
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });
}
