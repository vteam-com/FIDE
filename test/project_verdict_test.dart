import 'package:fide/models/overview_measure.dart';
import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/models/status_tone.dart';
import 'package:flutter_test/flutter_test.dart';

/// A verdict on a clean project over [measures].
ProjectVerdict _verdictOf(List<OverviewMeasure> measures) => ProjectVerdict(
  quality: const ProjectQuality(score: 100, issues: []),
  issues: const [],
  measures: measures,
  facts: const [],
);

void main() {
  const coverage = OverviewMeasure(
    kind: OverviewMeasureKind.coverage,
    tone: StatusTone.warning,
    score: 92,
    facts: ['38 files not loaded by any test run'],
  );
  const packages = OverviewMeasure(
    kind: OverviewMeasureKind.packages,
    tone: StatusTone.error,
    facts: ['1 package to review'],
  );
  const accessibility = OverviewMeasure(
    kind: OverviewMeasureKind.accessibility,
    tone: StatusTone.warning,
    score: 80,
  );
  const icons = OverviewMeasure(
    kind: OverviewMeasureKind.appIcons,
    tone: StatusTone.success,
  );

  test('lists what is worth a look, errors first, leaving out what the '
      'quality issues tell', () {
    final verdict = _verdictOf([coverage, packages, accessibility, icons]);
    expect(verdict.toLook, [packages, coverage]);
    expect(verdict.allGood, [icons]);
    expect(verdict.toLookCount, 2);
  });

  test('shows the measures with a score as gauges', () {
    final verdict = _verdictOf([coverage, packages, accessibility, icons]);
    expect(verdict.gauges, [coverage, accessibility]);
  });

  test('copies what is worth a look, one per line', () {
    final verdict = _verdictOf([coverage, packages, icons]);
    expect(
      verdict.toLookText,
      'Packages · 1 package to review\n'
      'Code coverage 92% · 38 files not loaded by any test run',
    );
  });

  test('tells a measure on one line, its score after its name', () {
    expect(
      coverage.label,
      'Code coverage 92% · 38 files not loaded by any test run',
    );
  });
}
