import 'package:fide/models/spelling_finding.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widget_services/spelling_card.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const root = '/project';
  const report = SpellingReport(
    rootPath: root,
    wordsChecked: 10,
    distinctWords: 5,
    findings: [
      SpellingFinding(path: '$root/lib/a.dart', line: 3, word: 'landsacpe'),
      SpellingFinding(path: '$root/lib/b.dart', line: 7, word: 'landsacpe'),
    ],
  );

  /// Pumps the open card of [report].
  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: SpellingCard(report, isExpanded: true)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The fill of the row named [name].
  Color? fillOf(WidgetTester tester, String name) => tester
      .widget<Container>(
        find
            .descendant(
              of: find.widgetWithText(TreeRow, name),
              matching: find.byType(Container),
            )
            .first,
      )
      .color;

  testWidgets('a word lists its places when tapped, each a row', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('landsacpe (2)'), findsOneWidget);
    expect(find.text('lib/a.dart'), findsNothing);

    await tester.tap(find.text('landsacpe (2)'));
    await tester.pumpAndSettle();
    expect(find.text('lib/a.dart'), findsOneWidget);
    expect(find.text('lib/b.dart'), findsOneWidget);

    await tester.tap(find.text('landsacpe (2)'));
    await tester.pumpAndSettle();
    expect(find.text('lib/a.dart'), findsNothing);
  });

  testWidgets('a row fills while the pointer is over it, buttons included', (
    tester,
  ) async {
    await pump(tester);
    final hover = AppTheme.hoverFill(
      tester.element(find.text('landsacpe (2)')),
    );
    expect(fillOf(tester, 'landsacpe (2)'), isNull);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    // Over the row's Accept button, at its far end
    await mouse.moveTo(tester.getCenter(find.byIcon(Icons.check)));
    await tester.pump();
    expect(fillOf(tester, 'landsacpe (2)'), hover);

    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(fillOf(tester, 'landsacpe (2)'), isNull);
  });
}
