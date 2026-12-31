import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/widget_services/coverage_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

/// A panel tall enough to show every row of the small reports.
const Size _tallPanel = Size(420, 1200);

void main() {
  const root = '/project';
  const cart = '$root/lib/cart.dart';
  const user = '$root/lib/data/user.dart';

  /// The gap named [name] on [lines] of the file at [path], of [kind].
  CoverageGap gap(
    String path,
    String name,
    List<int> lines, {
    CoverageGapKind kind = CoverageGapKind.untested,
  }) => CoverageGap(
    location: SourceLocation(path, lines.first),
    name: name,
    lines: lines,
    kind: kind,
  );

  /// The coverage of the file at [path], one line run, those of [gaps]
  /// never.
  FileCoverage file(String path, List<CoverageGap> gaps) => FileCoverage(
    path: path,
    state: CoverageState.measured,
    lineHits: {
      1: 1,
      for (final gap in gaps)
        for (final line in gap.lines) line: 0,
    },
    gaps: gaps,
  );

  /// A report of [files], measured.
  CoverageReport reportOf(List<FileCoverage> files) =>
      CoverageReport(rootPath: root, measuredAt: DateTime(2026), files: files);

  /// Pumps the view of [report]; returns what shows another one.
  Future<Future<void> Function(CoverageReport)> pump(
    WidgetTester tester,
    CoverageReport report,
  ) async {
    await tester.binding.setSurfaceSize(_tallPanel);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final shown = settableProvider<CoverageReport>((_) => report);
    final container = await pumpApp(
      tester,
      const CoverageView(),
      overrides: [
        coverageProvider.overrideWith((ref) async => ref.watch(shown)),
      ],
    );
    await tester.pumpAndSettle();
    return (next) async {
      container.read(shown.notifier).set(next);
      await tester.pumpAndSettle();
    };
  }

  /// Opens the row named [name].
  Future<void> open(WidgetTester tester, String name) async {
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  testWidgets('without a report says how to measure it', (tester) async {
    await pump(tester, CoverageReport(rootPath: root, measuredAt: null));

    expect(find.text('No report'), findsOneWidget);
    expect(
      find.text('Run All Tests in the Test panel to measure it'),
      findsOneWidget,
    );
    expect(find.text('Left to Cover'), findsNothing);
  });

  testWidgets('tells how far a good coverage is, and offers what code closes '
      'at once', (tester) async {
    await pump(
      tester,
      reportOf([
        file(cart, [
          gap(cart, 'main', [4], kind: CoverageGapKind.entryPoint),
          gap(cart, 'Cart.total', [9]),
        ]),
      ]),
    );

    expect(
      find.text('2 lines more to reach ${AppMetric.goodCoverage}%'),
      findsOneWidget,
    );
    expect(find.text('Quick Wins'), findsOneWidget);
    expect(find.text('Entry points'), findsOneWidget);
    expect(find.text('Ignore in Coverage'), findsWidgets);
    expect(find.text('Code no test runs'), findsNothing);
    expect(find.text('Run Affected Tests'), findsNothing);
  });

  testWidgets('opens a folder on its files, and a file on the declarations '
      'never run, each with Write Test', (tester) async {
    await pump(
      tester,
      reportOf([
        file(cart, [
          gap(cart, 'Cart.total', [9]),
        ]),
        file(user, [
          gap(user, 'User.name', [3, 4]),
        ]),
      ]),
    );

    final data = tester.getTopLeft(find.text('lib/data')).dy;
    expect(data, lessThan(tester.getTopLeft(find.text('lib')).dy));
    expect(find.text('user.dart'), findsNothing);

    await open(tester, 'lib/data');
    await open(tester, 'user.dart');

    expect(find.text('User.name'), findsOneWidget);
    expect(find.text('2 lines left'), findsNWidgets(3));
    expect(find.byTooltip('Write Test').hitTestable(), findsOneWidget);
    expect(find.text('Cart.total'), findsNothing);
  });

  testWidgets('a gap closed stays where it was, told covered, no row '
      'moving', (tester) async {
    final show = await pump(
      tester,
      reportOf([
        file(user, [
          gap(user, 'User.name', [3, 4]),
          gap(user, 'User.age', [6]),
        ]),
        file(cart, [
          gap(cart, 'Cart.total', [8, 9]),
        ]),
      ]),
    );
    await open(tester, 'lib/data');
    await open(tester, 'user.dart');
    double topOf(String name) => tester.getTopLeft(find.text(name)).dy;
    final before = [topOf('lib/data'), topOf('user.dart'), topOf('lib')];
    final gapTop = topOf('User.age');

    await show(
      reportOf([
        FileCoverage(
          path: user,
          state: CoverageState.measured,
          lineHits: const {1: 1, 3: 1, 4: 1, 6: 0},
          gaps: [
            gap(user, 'User.age', [6]),
          ],
        ),
        file(cart, [
          gap(cart, 'Cart.total', [8, 9]),
        ]),
      ]),
    );

    expect([topOf('lib/data'), topOf('user.dart'), topOf('lib')], before);
    expect(topOf('User.age'), gapTop);
    expect(find.textContaining('covered', findRichText: true), findsOneWidget);
    expect(find.byTooltip('Write Test').hitTestable(), findsOneWidget);
  });

  testWidgets('offers to run the affected tests once files changed', (
    tester,
  ) async {
    await pump(
      tester,
      reportOf([
        file(cart, const []),
        FileCoverage(path: user, state: CoverageState.stale),
      ]),
    );

    expect(find.text('Run Affected Tests'), findsOneWidget);
    await open(tester, 'Changed since measured');
    expect(find.textContaining('user.dart', findRichText: true), findsWidgets);
  });

  testWidgets('what is left to cover fills the panel to its bottom', (
    tester,
  ) async {
    const folderCount = 100;
    await pump(
      tester,
      reportOf([
        for (var i = 0; i < folderCount; i++)
          file('$root/lib/f$i/a.dart', [
            gap('$root/lib/f$i/a.dart', 'a', [2]),
          ]),
      ]),
    );

    expect(tester.getBottomLeft(find.byType(ListView)).dy, _tallPanel.height);
  });
}
