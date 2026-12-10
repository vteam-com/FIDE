import 'package:fide/constants/core_constants.dart';

/// How recently a package's authors released a version, telling whether
/// it is still maintained.
enum PackageFreshness {
  /// Its release dates are unknown, such as offline before pub listed it.
  unknown(penalty: 0),

  /// Released within [AppMetric.packageAgingDays].
  fresh(penalty: 0),

  /// No release for [AppMetric.packageAgingDays]: its authors may be
  /// moving on.
  aging(penalty: AppMetric.packageAgingPenalty),

  /// No release for [AppMetric.packageStaleDays]: likely unmaintained.
  stale(penalty: AppMetric.packageStalePenalty);

  const PackageFreshness({required this.penalty});

  /// Package-score points the package loses.
  final int penalty;

  /// The freshness of a package last released [age] ago; [unknown] when
  /// null.
  static PackageFreshness of(Duration? age) => switch (age?.inDays) {
    null => unknown,
    final days when days >= AppMetric.packageStaleDays => stale,
    final days when days >= AppMetric.packageAgingDays => aging,
    _ => fresh,
  };
}
