import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/overview_measure_kind.dart';

/// One plain fact about the code on the project overview: a figure and
/// what it counts, such as `212,496` `lines`, shown as a stat.
class OverviewFact {
  /// Creates the fact of [value], counting [label].
  const OverviewFact(this.value, this.label, {this.review});

  /// The fact of [count] [noun]s, the noun agreeing with the count:
  /// `1` `Dart file`, `796` `Dart files`; its place alone, with nothing to
  /// [review], while [count] is still to come, null.
  OverviewFact.counted(
    int? count,
    String noun, {
    String? plural,
    OverviewMeasureKind? review,
  }) : this(
         count?.localized ?? AppStrings.pendingValue,
         (count ?? 0).choose(noun, plural ?? '${noun}s'),
         review: count == null ? null : review,
       );

  /// What [value] counts, such as `lines`.
  final String label;

  /// The measure whose view or tab tells more about the fact, opened
  /// from it, such as the architecture graph for the layers; null when
  /// none does.
  final OverviewMeasureKind? review;

  /// The figure, such as `212,496` or `12%`.
  final String value;

  /// The fact on one line, `212,496 lines`.
  String get text => '$value $label';

  @override
  int get hashCode => Object.hash(value, label, review);

  @override
  bool operator ==(Object other) =>
      other is OverviewFact &&
      other.value == value &&
      other.label == label &&
      other.review == review;

  @override
  String toString() => text;
}
