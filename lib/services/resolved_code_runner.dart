import 'dart:async';

import 'package:fide/services/resolved_units.dart';

/// An analysis over a project's code resolved: its result from the
/// [ResolvedUnits] given.
typedef ResolvedAnalysis<T> = FutureOr<T> Function(ResolvedUnits units);

/// Runs analyses off the UI thread over one project's code resolved and
/// kept from one run to the next ([ResolvedUnits]), so each run resolves
/// only the files changed since the one before, and those depending on
/// them, and every analysis shares the one resolution.
abstract interface class ResolvedCodeRunner {
  /// [analysis]'s result over the project's files as saved on disk, never
  /// a change being checked; throws what it threw. [analysis] must
  /// capture nothing an isolate can't receive, as for `Isolate.run`, and
  /// so must what it returns.
  Future<T> runResolved<T>(ResolvedAnalysis<T> analysis);
}
