import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/overview_fact.dart';
import 'package:fide/models/overview_measure.dart';
import 'package:fide/models/project_quality.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/status_tone.dart';

/// The project overview's answer to "what should I do next?": the quality
/// score with how many things of each tone are worth a look, the issues and measures worth a look,
/// the most pressing first, the measures all good, and the plain facts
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

  /// The issues asking the user to act, the most pressing first: the
  /// quality's, then those of the measures outside it.
  final List<QualityIssue> issues;

  /// Every measure known so far, in the overview's order.
  final List<OverviewMeasure> measures;

  /// The project's quality score and its issues.
  final ProjectQuality quality;

  /// The measures all good.
  List<OverviewMeasure> get allGood => [
    for (final measure in measures)
      if (measure.isGood) measure,
  ];

  /// The code's facts on one line, as copied.
  String get factsText =>
      facts.map((fact) => fact.text).join(AppStrings.factSeparator);

  /// How many things worth a look each tone has, the most pressing first,
  /// a tone without any left out.
  Map<StatusTone, int> get toLookByTone {
    final counts = <StatusTone, int>{};
    for (final tone in [
      for (final issue in issues) issue.tone,
      for (final measure in toLook) measure.tone,
    ]) {
      counts[tone] = (counts[tone] ?? 0) + 1;
    }
    final tones = counts.keys.toList()
      ..sort((a, b) => _urgency(a).compareTo(_urgency(b)));
    return {for (final tone in tones) tone: counts[tone]!};
  }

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
