import 'package:fide/models/overview_check.dart';
import 'package:flutter/foundation.dart';

/// How far the project overview's checks are: every one of them, always
/// in the same order, whether its result is in or still to come.
@immutable
class OverviewProgress {
  /// Creates the progress of [checks].
  const OverviewProgress(this.checks);

  /// Every check, in the overview's order.
  final List<OverviewCheck> checks;

  /// How many checks have ended at least once.
  int get done => checks.where((check) => !check.isPending).length;

  /// Whether every check has ended at least once, so the verdict is final.
  bool get isComplete => done == checks.length;

  /// Whether a check runs, for the first time or again.
  bool get isRunning => checks.any((check) => check.isRunning);

  @override
  int get hashCode => Object.hashAll(checks);

  @override
  bool operator ==(Object other) =>
      other is OverviewProgress && listEquals(other.checks, checks);
}
