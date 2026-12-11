import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/editor_caret.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/source_location.dart';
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
}
