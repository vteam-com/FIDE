import 'package:fide/models/overview_measure_kind.dart';
import 'package:flutter/foundation.dart';

/// Where the analysis behind one measure of the project overview stands.
@immutable
class OverviewCheck {
  /// Creates the state of the check of [kind].
  const OverviewCheck(
    this.kind, {
    this.isRunning = false,
    this.hasFailed = false,
    this.hasResult = false,
  });

  /// Whether the last run failed.
  final bool hasFailed;

  /// Whether a run has given a result, kept while it runs again.
  final bool hasResult;

  /// Whether the check runs, for the first time or again.
  final bool isRunning;

  /// What is measured.
  final OverviewMeasureKind kind;

  /// Whether the check's first result is still to come.
  bool get isPending => isRunning && !hasResult && !hasFailed;

  @override
  int get hashCode => Object.hash(kind, isRunning, hasFailed, hasResult);

  @override
  bool operator ==(Object other) =>
      other is OverviewCheck &&
      other.kind == kind &&
      other.isRunning == isRunning &&
      other.hasFailed == hasFailed &&
      other.hasResult == hasResult;
}
