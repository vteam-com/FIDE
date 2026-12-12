import 'dart:async';

import 'package:fide/services/generations.dart';
import 'package:fide/services/serial_runs.dart';
import 'package:logging/logging.dart';

/// Logs the failures of jobs dropped once they started, which no one
/// waits for.
final Logger _logger = Logger('SupersedingJobs');

/// Runs jobs one at a time, through [SerialRuns], so none overlaps the
/// one before; a job is skipped when, by its turn, a later job of its
/// kind was queued, which supersedes it, or [reset] dropped every job
/// queued before, as what they were for changed.
///
/// Clicking through files so renders once, for the last.
class SupersedingJobs {
  /// Runs the jobs one at a time.
  final SerialRuns _runs = SerialRuns();

  /// Superseded by [reset]: the jobs queued before return at once.
  final Generations _generations = Generations();

  /// The id of the latest job of each kind.
  final Map<Object, int> _latest = {};

  /// Drops every job queued so far, such as when the project changed.
  void reset() => _generations.supersede();

  /// Runs [job] after the jobs before it, unless by its turn [isAlive]
  /// is false, [reset] dropped it, or a later job of the same [kind] was
  /// queued; a job without a kind is superseded by none. A job so skipped
  /// calls [onSuperseded] instead, such as to answer whoever waits for it.
  /// Whatever it throws, while not dropped, goes to [onError], which so
  /// sees every failure, as a job's caller would; a job that throws once
  /// dropped, a later job of its kind queued included, calls
  /// [onSuperseded], so every job ends answered.
  void add(
    Future<void> Function() job, {
    Object? kind,
    required bool Function() isAlive,
    required void Function(Object error) onError,
    void Function()? onSuperseded,
  }) {
    final generation = _generations.current;
    final id = kind == null ? null : _latest[kind] = (_latest[kind] ?? 0) + 1;
    bool kept() =>
        isAlive() &&
        _generations.holds(generation) &&
        (kind == null || _latest[kind] == id);
    var started = false;
    unawaited(
      _runs
          .run(() {
            started = true;
            return job();
          }, isCurrent: kept)
          .then(
            (_) {
              if (!started) onSuperseded?.call();
            },
            onError: (Object error) {
              // Dropped once it started, it still ends answered
              if (kept()) {
                onError(error);
              } else {
                _logger.warning('A dropped job failed: $error');
                onSuperseded?.call();
              }
            },
          ),
    );
  }
}
