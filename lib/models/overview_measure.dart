import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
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
  }) : isPending = false;

  /// Creates the measure of [kind] whose check is still to end.
  const OverviewMeasure.pending(this.kind)
    : tone = StatusTone.neutral,
      score = null,
      facts = const [QualityStrings.checkingNow],
      isPending = true;

  /// Creates the measure of [kind] whose check failed.
  const OverviewMeasure.failed(this.kind)
    : tone = StatusTone.neutral,
      score = null,
      facts = const [QualityStrings.didNotRun],
      isPending = false;

  /// The facts after the measure's name, such as `38 files not loaded by
  /// any test run`.
  final List<String> facts;

  /// Whether the measure's check is still to end.
  final bool isPending;

  /// What is measured.
  final OverviewMeasureKind kind;

  /// The score out of 100; null for a measure without one.
  final int? score;

  /// Whether the measure is all good, or worth a look.
  final StatusTone tone;

  /// Whether the measure is all good.
  bool get isGood => tone == StatusTone.success;

  /// The measure's name with its score, `Code coverage 92%`.
  String get title {
    final score = this.score;
    return score == null ? kind.label : '${kind.label} ${score.percent}';
  }

  /// The measure on one line: [title], then its [facts].
  String get label => [title, ...facts].join(AppStrings.factSeparator);
}
