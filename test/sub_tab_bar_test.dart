import 'package:fide/models/analyzer_review.dart';
import 'package:fide/widgets/container_counter.dart';
import 'package:fide/widgets/sub_tab_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

/// A width with room for every glyph and label.
const double _wide = 1400;

/// A side panel's default width, too narrow for the labels.
const double _narrow = 300;

/// The pending items each tab counts.
const int _count = 13;

void main() {
  /// Shows the Analyzer tab's reviews in a strip [width] wide, [selected]
  /// underlined.
  Future<void> pump(
    WidgetTester tester, {
    required double width,
    AnalyzerReview selected = AnalyzerReview.layout,
    ValueChanged<AnalyzerReview>? onSelected,
  }) async {
    tester.view
      ..physicalSize = const Size(_wide, _narrow)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      appOf(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: SubTabBar<AnalyzerReview>(
              values: AnalyzerReview.values,
              selected: selected,
              onSelected: onSelected ?? (_) {},
              count: (_) => _count,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows every glyph and label when there is room', (tester) async {
    await pump(tester, width: _wide);
    for (final review in AnalyzerReview.values) {
      expect(find.text(review.label), findsOneWidget);
      expect(find.byIcon(review.icon), findsOneWidget);
    }
  });

  testWidgets('drops the glyphs before any label', (tester) async {
    await pump(tester, width: _wide);
    // Just short of what the glyphs and labels take together
    final full = tester.getRect(find.byType(Tab).last).right;
    await pump(tester, width: full);
    for (final review in AnalyzerReview.values) {
      expect(find.text(review.label), findsOneWidget);
      expect(find.byIcon(review.icon), findsNothing);
    }
  });

  testWidgets('keeps every tab in sight in a narrow panel', (tester) async {
    AnalyzerReview? picked;
    for (final selected in AnalyzerReview.values) {
      await pump(
        tester,
        width: _narrow,
        selected: selected,
        onSelected: (review) => picked = review,
      );
      expect(tester.takeException(), isNull);
      expect(find.text(selected.label), findsOneWidget);
      for (final review in AnalyzerReview.values) {
        final glyph = tester.getRect(find.byIcon(review.icon));
        expect(glyph.left, greaterThanOrEqualTo(0));
        expect(glyph.right, lessThanOrEqualTo(_narrow));
        expect(find.byTooltip(review.label), findsOneWidget);
      }
      final counts = find.byType(ContainerCounter);
      expect(counts, findsNWidgets(AnalyzerReview.values.length));
      expect(tester.getRect(counts.last).right, lessThanOrEqualTo(_narrow));
    }
    // A tab showing its glyph alone is still picked by a click
    await tester.tap(find.byIcon(AnalyzerReview.repeated.icon));
    expect(picked, AnalyzerReview.repeated);
  });
}
