import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/attention_kind.dart';
import 'package:fide/models/overview_check.dart';
import 'package:fide/models/overview_measure.dart';
import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/overview_progress.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widget_services/overview_measure_row.dart';
import 'package:fide/widget_services/project_verdict_card.dart';
import 'package:fide/widgets/figure_stat.dart';
import 'package:fide/widgets/score_ring.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

/// A column narrower than the verdict beside the ring, as when both side
/// panels are expanded.
const double _narrowWidth = 320;

/// A column with room for the verdict beside the ring.
const double _wideWidth = 800;

/// The score of the verdict shown.
const int _score = 94;

/// A verdict needing attention, with one warning and one measure all good.
const ProjectVerdict _verdict = ProjectVerdict(
  quality: ProjectQuality(
    score: _score,
    issues: [QualityIssue(label: 'Weak packages: 3 packages', aiVerb: null)],
  ),
  issues: [QualityIssue(label: 'Weak packages: 3 packages', aiVerb: null)],
  measures: [
    OverviewMeasure(
      kind: OverviewMeasureKind.accessibility,
      tone: StatusTone.success,
      score: 100,
    ),
  ],
  facts: [],
);

/// Every check done, the code's with a warning.
const OverviewProgress _done = OverviewProgress([
  OverviewCheck(OverviewMeasureKind.code, hasResult: true),
  OverviewCheck(OverviewMeasureKind.spelling, hasResult: true),
]);

/// The code checked, the spelling still to come.
const OverviewProgress _halfway = OverviewProgress([
  OverviewCheck(OverviewMeasureKind.code, hasResult: true),
  OverviewCheck(OverviewMeasureKind.spelling, isRunning: true),
]);

/// The figure over the tally of [kind].
String _tallyOf(WidgetTester tester, AttentionKind kind) => tester
    .widget<FigureStat>(find.widgetWithText(FigureStat, kind.label))
    .value;

/// Pumps [child] in a column [width] wide.
Future<void> _pumpAt(WidgetTester tester, double width, Widget child) =>
    pumpApp(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    );

void main() {
  testWidgets('a narrow card puts the verdict under the ring, so no word '
      'breaks', (tester) async {
    await _pumpAt(
      tester,
      _narrowWidth,
      const ProjectVerdictCard(_verdict, progress: _done),
    );

    final ring = tester.getRect(find.byType(ScoreRing));
    final verdict = tester.getRect(find.text(QualityStrings.needsAttention));
    expect(verdict.top, greaterThanOrEqualTo(ring.bottom));
    // The headline fits on its line
    expect(verdict.height, lessThan(ring.height));
  });

  testWidgets('a wide card puts the verdict beside the ring', (tester) async {
    await _pumpAt(
      tester,
      _wideWidth,
      const ProjectVerdictCard(_verdict, progress: _done),
    );

    final ring = tester.getRect(find.byType(ScoreRing));
    final verdict = tester.getRect(find.text(QualityStrings.needsAttention));
    expect(verdict.left, greaterThanOrEqualTo(ring.right));
  });

  testWidgets('tallies what is worth a look by kind once every check is done', (
    tester,
  ) async {
    await _pumpAt(
      tester,
      _wideWidth,
      const ProjectVerdictCard(_verdict, progress: _done),
    );

    expect(_tallyOf(tester, AttentionKind.warning), '1');
    expect(_tallyOf(tester, AttentionKind.error), '0');
    expect(find.text('$_score'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('tells the progress, not a verdict, while a check is to come', (
    tester,
  ) async {
    await _pumpAt(
      tester,
      _wideWidth,
      const ProjectVerdictCard(_verdict, progress: _halfway),
    );

    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('$_score'), findsNothing);
    expect(find.text(QualityStrings.checking), findsOneWidget);
    expect(find.text(QualityStrings.needsAttention), findsNothing);
    // What is found so far shows; none yet never reads as zero
    expect(_tallyOf(tester, AttentionKind.warning), '1');
    expect(_tallyOf(tester, AttentionKind.error), AppStrings.pendingValue);
  });

  testWidgets('the row of a check to come is as tall as its result, which '
      'takes its place', (tester) async {
    const kind = OverviewMeasureKind.spelling;
    final name = find.textContaining(kind.label);
    await _pumpAt(
      tester,
      _wideWidth,
      const OverviewMeasureRow(OverviewMeasure.pending(kind)),
    );
    expect(find.byType(LoadingIndicator), findsOneWidget);
    final pending = tester.getTopLeft(name);
    final height = tester.getSize(find.byType(OverviewMeasureRow)).height;

    await _pumpAt(
      tester,
      _wideWidth,
      const OverviewMeasureRow(
        OverviewMeasure(kind: kind, tone: StatusTone.success),
      ),
    );
    expect(find.byType(LoadingIndicator), findsNothing);
    expect(tester.getTopLeft(name), pending);
    expect(tester.getSize(find.byType(OverviewMeasureRow)).height, height);
  });

  testWidgets('an issue offers its How to Fix at a chevron', (tester) async {
    await _pumpAt(
      tester,
      _wideWidth,
      const IssueRow(
        QualityIssue(
          title: 'Dead code',
          label: 'Dead code: -1% (9 issues)',
          guidance: 'Remove it.',
          aiVerb: null,
        ),
      ),
    );

    expect(find.byIcon(AppIcon.review), findsOneWidget);
    expect(find.byIcon(AppIcon.lightBulb), findsNothing);
  });

  testWidgets('an issue too long for its row wraps instead of being cut', (
    tester,
  ) async {
    const label =
        'Weak packages: -6% (3 packages below the score a package needs)';
    await _pumpAt(
      tester,
      _narrowWidth,
      const IssueRow(QualityIssue(label: label, aiVerb: null)),
    );

    final text = tester.widget<Text>(find.text(label));
    expect(text.maxLines, isNull);
    expect(text.overflow, isNull);
    expect(tester.takeException(), isNull);
  });
}
