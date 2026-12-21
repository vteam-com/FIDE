import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/editor_caret.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/providers/ai_prompt_quote.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/widget_services/caret_action.dart';
import 'package:fide/widgets/icon_menu_item.dart';
import 'package:fide/widgets/icon_menu_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const root = '/project';
  const cart = '$root/lib/cart.dart';
  const lineText = '  int total() => count;';

  /// The first line of the gap, and the line after it, which runs.
  const gapLine = 4;
  const coveredLine = gapLine + 1;

  /// The caret on the name `total` at the 1-based [line] of the cart.
  EditorCaret caretOn(int line) {
    final column = lineText.indexOf('total') + 1;
    return EditorCaret.at(
      filePath: cart,
      line: line,
      lineText: lineText,
      lineOffset: 0,
      caretColumn: column,
      selectionStart: column - 1,
      selected: '',
    );
  }

  /// The cart's coverage report, its [gapLine] in a gap of [kind].
  CoverageReport reportWith(CoverageGapKind kind) => CoverageReport(
    rootPath: root,
    measuredAt: DateTime(2026),
    files: [
      FileCoverage(
        path: cart,
        state: CoverageState.measured,
        lineHits: const {gapLine: 0, coveredLine: 1},
        gaps: [
          CoverageGap(
            location: SourceLocation(cart, gapLine),
            name: 'Cart.total',
            lines: const [gapLine],
            kind: kind,
          ),
        ],
      ),
    ],
  );

  /// The rows of the caret menu at [line] of the cart, with [report].
  Future<List<IconMenuRow>> menuAt(
    WidgetTester tester,
    CoverageReport report,
    int line,
  ) async {
    final container = ProviderContainer(
      overrides: [coverageProvider.overrideWith((_) async => report)],
    );
    addTearDown(container.dispose);
    await container.read(coverageProvider.future);
    late List<PopupMenuEntry<VoidCallback>> items;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              items = CaretAction.menuItems(context, ref, caretOn(line));
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    return [
      for (final item in items.whereType<IconMenuItem<VoidCallback>>())
        item.child! as IconMenuRow,
    ];
  }

  for (final kind in CoverageGapKind.values) {
    testWidgets('on a line of ${kind.title.toLowerCase()} offers '
        '${kind.actionLabel}', (tester) async {
      final rows = await menuAt(tester, reportWith(kind), gapLine);

      final entries = rows.where((row) => row.label == kind.actionLabel);
      expect(entries, hasLength(1));
      expect(entries.single.icon, kind.actionIcon);
      // The one coverage entry is the gap's kind's, no other kind's
      for (final other in CoverageGapKind.values) {
        if (other.actionLabel == kind.actionLabel) continue;
        expect(
          rows.map((row) => row.label),
          isNot(contains(other.actionLabel)),
        );
      }
    });
  }

  testWidgets('on a covered line offers no coverage entry', (tester) async {
    final rows = await menuAt(
      tester,
      reportWith(CoverageGapKind.untested),
      coveredLine,
    );

    final labels = [for (final row in rows) row.label];
    expect(labels, isNotEmpty);
    for (final kind in CoverageGapKind.values) {
      expect(labels, isNot(contains(kind.actionLabel)));
    }
  });

  testWidgets('on a line with an issue leads with its fixes', (tester) async {
    final container = ProviderContainer(
      overrides: [
        qualityIssuesProvider.overrideWithValue([
          const QualityIssue(
            label: 'Dead parameters',
            aiVerb: null,
            quickFixes: [QuickFix.removeDeadParameters],
            findings: [
              QualityFinding(
                location: SourceLocation(cart, gapLine),
                text: 'total() · count · never passed',
                fix: SourceFix(QualityStrings.removeParameter, []),
              ),
              QualityFinding(
                location: SourceLocation(cart, coveredLine),
                text: 'total() · other · never passed',
              ),
            ],
          ),
        ]),
      ],
    );
    addTearDown(container.dispose);
    late List<PopupMenuEntry<VoidCallback>> items;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              items = CaretAction.menuItems(context, ref, caretOn(gapLine));
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    final labels = [
      for (final item in items.whereType<IconMenuItem<VoidCallback>>())
        (item.child! as IconMenuRow).label,
    ];
    // The finding's own fix, not the whole issue's quick fix
    expect(labels.take(2), [
      QualityStrings.removeParameter,
      AppStrings.howToFix,
    ]);
    expect(labels, isNot(contains(QualityStrings.removeDeadParameters)));
  });

  /// The quote Ask AI puts in the AI panel's prompt for [caret], in the
  /// project at [root].
  Future<String?> quoteOf(WidgetTester tester, EditorCaret caret) async {
    final container = ProviderContainer(
      overrides: [currentProjectPathProvider.overrideWith((_) => root)],
    );
    addTearDown(container.dispose);
    late WidgetRef widgetRef;
    late BuildContext buildContext;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              widgetRef = ref;
              buildContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    expect(CaretAction.askAi.appliesTo(caret, widgetRef), isTrue);
    await CaretAction.askAi.run(buildContext, widgetRef, caret);
    return container.read(aiPromptQuoteProvider);
  }

  testWidgets('Ask AI quotes the lines selected', (tester) async {
    final caret = EditorCaret.at(
      filePath: cart,
      line: 3,
      lineText: lineText,
      lineOffset: 0,
      caretColumn: 1,
      selectionStart: 0,
      selected: '',
      firstLine: 3,
      lastLine: 7,
    );

    expect(await quoteOf(tester, caret), 'lib/cart.dart:3-7');
  });

  testWidgets('Ask AI quotes the caret line of a file not open', (
    tester,
  ) async {
    expect(await quoteOf(tester, caretOn(gapLine)), 'lib/cart.dart:$gapLine');
  });

  testWidgets('Ask AI is not offered outside the open project', (tester) async {
    final container = ProviderContainer(
      overrides: [currentProjectPathProvider.overrideWith((_) => '/other')],
    );
    addTearDown(container.dispose);
    late bool applies;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              applies = CaretAction.askAi.appliesTo(caretOn(gapLine), ref);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(applies, isFalse);
  });
}
