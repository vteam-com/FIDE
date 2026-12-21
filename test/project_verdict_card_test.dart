import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/overview_measure.dart';
import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widget_services/project_verdict_card.dart';
import 'package:fide/widgets/score_ring.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

/// Pumps [child] in a column [width] wide.
Future<void> _pumpAt(WidgetTester tester, double width, Widget child) =>
    tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('a narrow card puts the verdict under the ring, so no word '
      'breaks', (tester) async {
    await _pumpAt(tester, _narrowWidth, const ProjectVerdictCard(_verdict));

    final ring = tester.getRect(find.byType(ScoreRing));
    final verdict = tester.getRect(find.text(AppStrings.needsAttention));
    expect(verdict.top, greaterThanOrEqualTo(ring.bottom));
    // The headline fits on its line
    expect(verdict.height, lessThan(ring.height));
  });

  testWidgets('a wide card puts the verdict beside the ring', (tester) async {
    await _pumpAt(tester, _wideWidth, const ProjectVerdictCard(_verdict));

    final ring = tester.getRect(find.byType(ScoreRing));
    final verdict = tester.getRect(find.text(AppStrings.needsAttention));
    expect(verdict.left, greaterThanOrEqualTo(ring.right));
  });

  testWidgets('counts what is worth a look by tone and what is all good', (
    tester,
  ) async {
    await _pumpAt(tester, _wideWidth, const ProjectVerdictCard(_verdict));

    expect(find.text('1 warning'), findsOneWidget);
    expect(find.text('1 ${AppStrings.allGood.toLowerCase()}'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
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
