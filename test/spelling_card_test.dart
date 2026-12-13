import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/spelling_finding.dart';
import 'package:fide/models/spelling_report.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widget_services/spelling_card.dart';
import 'package:fide/widgets/section_panel.dart';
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
    appDistinctWords: 5,
    findings: [
      SpellingFinding(
        location: SourceLocation('$root/lib/a.dart', 3),
        word: 'landsacpe',
      ),
      SpellingFinding(
        location: SourceLocation('$root/lib/b.dart', 7),
        word: 'landsacpe',
      ),
    ],
  );

  /// Pumps the open card of [report].
  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: SpellingCard(report))),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The fill of the row named [name].
  Color fillOf(WidgetTester tester, String name) => tester
      .widget<ColoredBox>(
        find
            .descendant(
              of: find.widgetWithText(TreeRow, name),
              matching: find.byType(ColoredBox),
            )
            .first,
      )
      .color;

  testWidgets('a word lists its places when tapped, each a row', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('landsacpe'), findsOneWidget);
    expect(find.text('lib/a.dart'), findsNothing);

    await tester.tap(find.text('landsacpe'));
    await tester.pumpAndSettle();
    expect(find.text('lib/a.dart'), findsOneWidget);
    expect(find.text('lib/b.dart'), findsOneWidget);

    await tester.tap(find.text('landsacpe'));
    await tester.pumpAndSettle();
    expect(find.text('lib/a.dart'), findsNothing);
  });

  testWidgets('a row fills while the pointer is over it, buttons included', (
    tester,
  ) async {
    await pump(tester);
    final hover = AppTheme.hoverFill(tester.element(find.text('landsacpe')));
    expect(fillOf(tester, 'landsacpe'), Colors.transparent);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    // Over the row's Accept button, at its far end
    await mouse.moveTo(
      tester.getCenter(
        find.byTooltip(AppStrings.acceptWord).hitTestable().first,
      ),
    );
    await tester.pump();
    expect(fillOf(tester, 'landsacpe'), hover);

    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(fillOf(tester, 'landsacpe'), Colors.transparent);
  });

  testWidgets('a word and each of its places offer Ignore in Code', (
    tester,
  ) async {
    await pump(tester);
    expect(
      find.byTooltip(AppStrings.ignoreInCode).hitTestable(),
      findsOneWidget,
    );

    await tester.tap(find.text('landsacpe'));
    await tester.pumpAndSettle();
    expect(
      find.byTooltip(AppStrings.ignoreInCode).hitTestable(),
      findsNWidgets(3),
    );
  });

  testWidgets('words only the tests hold are listed apart from the app\'s', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SpellingCard(
              SpellingReport(
                rootPath: root,
                wordsChecked: 10,
                distinctWords: 5,
                appDistinctWords: 4,
                findings: [
                  SpellingFinding(
                    location: SourceLocation('$root/lib/a.dart', 3),
                    word: 'landsacpe',
                  ),
                  SpellingFinding(
                    location: SourceLocation('$root/test/a_test.dart', 2),
                    word: 'extrato',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final app = tester.getTopLeft(find.text(AppStrings.app)).dy;
    final tests = tester.getTopLeft(find.text(AppStrings.tests)).dy;
    expect(
      tester.getTopLeft(find.text('landsacpe')).dy,
      inExclusiveRange(app, tests),
    );
    expect(tester.getTopLeft(find.text('extrato')).dy, greaterThan(tests));
  });

  testWidgets('the filter shows the words matching it as it is typed', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('landsacpe'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'orlando');
    await tester.pumpAndSettle();
    expect(find.text('landsacpe'), findsNothing);

    await tester.enterText(find.byType(TextField), 'lands');
    await tester.pumpAndSettle();
    expect(find.text('landsacpe'), findsOneWidget);
  });

  testWidgets('the app\'s words are in their own box, the Tests box shown '
      'only while the tests alone hold some', (tester) async {
    await pump(tester);
    expect(
      find.ancestor(
        of: find.text('landsacpe'),
        matching: find.byWidgetPredicate(
          (widget) => widget is SectionPanel && widget.title == AppStrings.app,
        ),
      ),
      findsOneWidget,
    );
    expect(find.text(AppStrings.tests), findsNothing);
  });

  testWidgets('each box offers Accept All and Ignore of its words', (
    tester,
  ) async {
    await pump(tester);
    for (final label in [AppStrings.acceptAll, AppStrings.ignore]) {
      expect(
        find.descendant(
          of: find.widgetWithText(SectionPanel, AppStrings.app),
          matching: find.text(label),
        ),
        findsOneWidget,
      );
    }
  });
}
