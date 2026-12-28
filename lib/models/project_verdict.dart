import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/attention_kind.dart';
import 'package:fide/models/overview_check.dart';
import 'package:fide/models/overview_fact.dart';
import 'package:fide/models/overview_measure.dart';
import 'package:fide/models/overview_progress.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/status_tone.dart';

/// The project overview's answer to "what should I do next?": the quality
/// score, the issues and measures worth a look, counted by
/// [AttentionKind], the other measures, and the plain facts
/// about the code.
class ProjectVerdict {
  /// Creates the verdict of [quality] over [issues] and [measures], with
  /// [facts].
  const ProjectVerdict({
    required this.quality,
    required this.issues,
    required this.measures,
    required this.facts,
  });

  /// The code's size and tests, each a figure and what it counts.
  final List<OverviewFact> facts;

  /// The issues worth a look, lints included: the quality's, then those of the measures outside it.
  final List<QualityIssue> issues;

  /// Every measure known so far, in the overview's order.
  final List<OverviewMeasure> measures;

  /// The project's quality score and its issues; null until the code is
  /// analyzed.
  final ProjectQuality? quality;

  /// The measures not worth a look, each in the place [progress] gives its
  /// check: all good, still to come, or whose check did not run. With what
  /// is worth a look, every check shows once.
  List<OverviewMeasure> settledIn(OverviewProgress progress) => [
    for (final check in progress.checks) ?_settled(check),
  ];

  /// The measure of [check] as [settledIn] lists it; null when it is told
  /// as worth a look, or has nothing to tell.
  OverviewMeasure? _settled(OverviewCheck check) {
    final kind = check.kind;
    final measure = measures.where((other) => other.kind == kind).firstOrNull;
    final isGood = measure?.isGood ?? false;
    if (check.hasFailed && (isGood || measure == null)) {
      return kind.isFailureAnIssue ? null : OverviewMeasure.failed(kind);
    }
    // What a source of the quality found is listed once the quality is in
    final isUnlisted =
        quality == null && kind.isQualitySource && measure != null && !isGood;
    if (check.isPending || isUnlisted) return OverviewMeasure.pending(kind);
    return isGood ? measure : null;
  }

  /// The code's facts on one line, as copied.
  String get factsText =>
      facts.map((fact) => fact.text).join(AppStrings.factSeparator);

  /// The [issues] of [kind], in their order.
  List<QualityIssue> issuesOf(AttentionKind kind) => [
    for (final issue in issues)
      if (AttentionKind.ofIssue(issue) == kind) issue,
  ];

  /// How many things worth a look are of [kind]: its issues, and for the
  /// actions the measures of [toLook] too.
  int countOf(AttentionKind kind) =>
      issuesOf(kind).length +
      (kind == AttentionKind.action ? toLook.length : 0);

  /// The measures worth a look that no issue of [issues] tells already,
  /// errors first, then warnings, then the rest.
  List<OverviewMeasure> get toLook => [
    for (final measure in measures)
      if (!measure.isGood && !measure.kind.isQualitySource) measure,
  ]..sort((a, b) => _urgency(a.tone).compareTo(_urgency(b.tone)));

  /// What is worth a look as Copy Findings copies it: the issues as the
  /// Quality view's copy shares them ([QualityIssue.shareTextOf]), then
  /// the measures, one per line.
  String get toLookText => [
    if (issues.isNotEmpty) QualityIssue.shareTextOf(issues),
    if (toLook.isNotEmpty) toLook.map((measure) => measure.label).join('\n'),
  ].join('\n\n');

  /// How many things are worth a look: [issues] and [toLook] together.
  int get toLookCount => issues.length + toLook.length;

  /// The tones worth a look, the most pressing first; any other ranks
  /// after them.
  static const List<StatusTone> _byUrgency = [
    StatusTone.error,
    StatusTone.warning,
  ];

  /// Where a measure of [tone] ranks among those worth a look, lowest
  /// first.
  static int _urgency(StatusTone tone) {
    final rank = _byUrgency.indexOf(tone);
    return rank < 0 ? _byUrgency.length : rank;
  }
}
