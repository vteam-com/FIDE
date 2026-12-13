import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/overview_measure_kind.dart';
import 'package:fide/models/status_tone.dart';

/// One measure of the project as the overview sums it up: what it
/// measures, its score when it has one, whether it is all good (a
/// [StatusTone.success] tone) or worth a look, and the facts telling why.
class OverviewMeasure {
  /// Creates the measure of [kind], in [tone], scoring [score], told by
  /// [facts].
  const OverviewMeasure({
    required this.kind,
    required this.tone,
    this.score,
    this.facts = const [],
  });

  /// The facts after the measure's name, such as `38 files not loaded by
  /// any test run`.
  final List<String> facts;

  /// What is measured.
  final OverviewMeasureKind kind;

  /// The score out of 100; null for a measure without one.
  final int? score;

  /// Whether the measure is all good, or worth a look.
  final StatusTone tone;

  /// Whether the measure shows as a gauge beside the quality score.
  bool get isGauge => kind.isGauge && score != null;

  /// Whether the measure is all good.
  bool get isGood => tone == StatusTone.success;

  /// The measure's name with its score, `Code coverage 92%`.
  String get title {
    final score = this.score;
    return score == null ? kind.label : '${kind.label} $score%';
  }

  /// The measure on one line: [title], then its [facts].
  String get label => [title, ...facts].join(AppStrings.factSeparator);
}
