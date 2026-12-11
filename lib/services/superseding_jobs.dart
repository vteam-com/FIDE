import 'dart:async';

import 'package:fide/services/serial_runs.dart';

/// Runs jobs one at a time, through [SerialRuns], so none overlaps the
/// one before; a job is skipped when, by its turn, a later job of its
/// kind was queued, which supersedes it, or [reset] dropped every job
/// queued before, as what they were for changed.
///
/// Clicking through files so renders once, for the last.
class SupersedingJobs {
  /// Runs the jobs one at a time.
  final SerialRuns _runs = SerialRuns();

  /// Bumped by [reset]: the jobs queued before return at once.
  int _generation = 0;

  /// The id of the latest job of each kind.
  final Map<Object, int> _latest = {};

  /// Drops every job queued so far, such as when the project changed.
  void reset() => _generation++;

  /// Runs [job] after the jobs before it, unless by its turn [isAlive]
  /// is false, [reset] dropped it, or a later job of the same [kind] was
  /// queued; a job without a kind is superseded by none. What it throws,
  /// while not dropped, goes to [onError].
  void add(
    Future<void> Function() job, {
    Object? kind,
    required bool Function() isAlive,
    required void Function(Object error) onError,
  }) {
    final generation = _generation;
    final id = kind == null ? null : _latest[kind] = (_latest[kind] ?? 0) + 1;
    bool kept() => isAlive() && generation == _generation;
    unawaited(
      _runs
          .run(
            job,
            isCurrent: () => kept() && (kind == null || _latest[kind] == id),
          )
          .catchError((Object error) {
            if (kept()) onError(error);
          }),
    );
  }
}
