import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/attention_kind.dart';
import 'package:fide/models/dart_analysis.dart';
import 'package:fide/models/overview_check.dart';
import 'package:fide/models/overview_fact.dart';
import 'package:fide/models/overview_measure.dart';
import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/overview_progress.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/models/quality_issue.dart';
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
    score: 82,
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
    expect(verdict.toLookCount, 2);
  });

  test('every check shows once: worth a look, or in its place', () {
    const progress = OverviewProgress([
      OverviewCheck(OverviewMeasureKind.dartAnalyzer, hasFailed: true),
      OverviewCheck(OverviewMeasureKind.accessibility, hasResult: true),
      OverviewCheck(OverviewMeasureKind.packages, hasFailed: true),
      OverviewCheck(OverviewMeasureKind.coverage, hasResult: true),
      OverviewCheck(OverviewMeasureKind.spelling, isRunning: true),
      OverviewCheck(OverviewMeasureKind.appIcons, hasResult: true),
    ]);
    final settled = _verdictOf([icons, coverage, accessibility])
        .settledIn(progress);
    // The coverage is worth a look; the quality's issues tell the
    // accessibility and that dart analyze did not run
    expect(settled.map((measure) => measure.kind), [
      OverviewMeasureKind.packages,
      OverviewMeasureKind.spelling,
      OverviewMeasureKind.appIcons,
    ]);
    expect(settled.map((measure) => measure.isPending), [false, true, false]);
    expect(settled.first.facts, [QualityStrings.didNotRun]);
  });

  test('a source of the quality holds its place until its issues are '
      'listed', () {
    const verdict = ProjectVerdict(
      quality: null,
      issues: [],
      measures: [accessibility],
      facts: [],
    );
    final settled = verdict.settledIn(
      const OverviewProgress([
        OverviewCheck(OverviewMeasureKind.accessibility, hasResult: true),
      ]),
    );
    expect(settled.single.isPending, isTrue);
  });

  test('counts what is worth a look by kind, the measures as actions', () {
    final verdict = ProjectVerdict(
      quality: const ProjectQuality(score: 90, issues: []),
      issues: const [
        QualityIssue(label: 'Magic numbers'),
        QualityIssue(label: 'Broken', tone: StatusTone.error),
        QualityIssue(
          title: DartAnalysis.title,
          label: 'Dart analyzer: -1% (3 infos)',
          tone: StatusTone.info,
        ),
        QualityIssue(label: 'Large files', tone: StatusTone.info),
      ],
      measures: [coverage, packages, accessibility, icons],
      facts: const [],
    );
    expect(
      {for (final kind in AttentionKind.values) kind: verdict.countOf(kind)},
      {
        AttentionKind.error: 1,
        AttentionKind.warning: 1,
        AttentionKind.lint: 1,
        // The large files, the coverage and the packages
        AttentionKind.action: 3,
      },
    );
  });

  test('tells an issue by its heading, what it found apart', () {
    const issue = QualityIssue(
      title: 'Dead code',
      label: 'Dead code: -1% (9 issues)',
    );
    expect(issue.heading, 'Dead code');
    expect(issue.detail, '-1% (9 issues)');
    const plain = QualityIssue(label: 'SDK constraint below');
    expect(plain.heading, 'SDK constraint below');
    expect(plain.detail, isNull);
  });

  test('copies the facts on one line', () {
    final verdict = ProjectVerdict(
      quality: const ProjectQuality(score: 90, issues: []),
      issues: const [],
      measures: const [],
      facts: [
        OverviewFact.counted(2, 'line'),
        const OverviewFact('12%', 'comment lines'),
      ],
    );
    expect(verdict.factsText, '2 lines · 12% comment lines');
  });

  test('copies what is worth a look, one per line', () {
    final verdict = _verdictOf([coverage, packages, icons]);
    expect(
      verdict.toLookText,
      'Packages · 1 package to review\n'
      'Code coverage 82% · 38 files not loaded by any test run',
    );
  });

  test('tells a measure on one line, its score after its name', () {
    expect(
      coverage.label,
      'Code coverage 82% · 38 files not loaded by any test run',
    );
  });
}
