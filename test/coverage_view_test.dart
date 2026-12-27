import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/widget_services/coverage_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

void main() {
  const root = '/project';
  const cart = '$root/lib/cart.dart';

  /// Pumps the view of [report].
  Future<void> pump(WidgetTester tester, CoverageReport report) async {
    await pumpApp(
      tester,
      const CoverageView(),
      overrides: [coverageProvider.overrideWith((_) async => report)],
    );
    await tester.pumpAndSettle();
  }

  testWidgets('without a report says how to measure it', (tester) async {
    await pump(tester, CoverageReport(rootPath: root, measuredAt: null));

    expect(find.text('No report'), findsOneWidget);
    expect(
      find.text('Run All Tests in the Test panel to measure it'),
      findsOneWidget,
    );
    expect(find.text('Path to 100%'), findsNothing);
  });

  testWidgets('lists the steps to complete coverage and the files left, '
      'each opening its gaps', (tester) async {
    await pump(
      tester,
      CoverageReport(
        rootPath: root,
        measuredAt: DateTime(2026),
        files: [
          FileCoverage(
            path: cart,
            state: CoverageState.measured,
            lineHits: {3: 1, 4: 0, 9: 0},
            gaps: [
              CoverageGap(
                location: SourceLocation(cart, 2),
                name: 'main',
                lines: [4],
                kind: CoverageGapKind.entryPoint,
              ),
              CoverageGap(
                location: SourceLocation(cart, 8),
                name: 'Cart.total',
                lines: [9],
                kind: CoverageGapKind.untested,
              ),
            ],
          ),
          FileCoverage(path: '$root/lib/new.dart', state: CoverageState.stale),
        ],
      ),
    );

    expect(find.text('Entry points'), findsOneWidget);
    expect(find.text('1 line → 50%'), findsOneWidget);
    expect(find.text('Ignore in Coverage'), findsWidgets);
    expect(find.text('Code no test runs'), findsOneWidget);
    expect(find.text('1 line → 100%'), findsOneWidget);
    expect(find.text('Changed since measured'), findsOneWidget);
    expect(find.text('Cart.total'), findsNothing);

    await tester.tap(find.text('Code no test runs'));
    await tester.pumpAndSettle();
    expect(find.text('Cart.total'), findsOneWidget);
    expect(find.byTooltip('Write Test'), findsWidgets);

    await tester.tap(find.text('lib/cart.dart'));
    await tester.pumpAndSettle();
    expect(find.text('Cart.total'), findsNWidgets(2));
    expect(find.text('main'), findsOneWidget);
  });

  testWidgets('lists the files left to cover, the most covered first', (
    tester,
  ) async {
    FileCoverage file(String name, Map<int, int> hits) => FileCoverage(
      path: '$root/lib/$name',
      state: CoverageState.measured,
      lineHits: hits,
    );
    await pump(
      tester,
      CoverageReport(
        rootPath: root,
        measuredAt: DateTime(2026),
        files: [
          file('low.dart', {1: 1, 2: 0, 3: 0, 4: 0}),
          file('high.dart', {1: 1, 2: 1, 3: 1, 4: 0}),
          file('b_half.dart', {1: 1, 2: 0}),
          file('a_half.dart', {1: 1, 2: 0}),
        ],
      ),
    );

    final rows = [
      for (final name in ['high', 'a_half', 'b_half', 'low'])
        tester.getTopLeft(find.text('lib/$name.dart')).dy,
    ];
    expect(rows, [...rows]..sort());
  });

  testWidgets('the files left to cover fill the panel to its bottom', (
    tester,
  ) async {
    const panel = Size(420, 1200);
    const fileCount = 100;
    await tester.binding.setSurfaceSize(panel);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pump(
      tester,
      CoverageReport(
        rootPath: root,
        measuredAt: DateTime(2026),
        files: [
          for (var i = 0; i < fileCount; i++)
            FileCoverage(
              path: '$root/lib/file_$i.dart',
              state: CoverageState.measured,
              lineHits: {1: 1, 2: 0},
            ),
        ],
      ),
    );

    expect(tester.getBottomLeft(find.byType(ListView)).dy, panel.height);
  });
}
