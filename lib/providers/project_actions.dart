import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/readable_error.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Runs a panel's actions on the open project: each marks the state busy
/// until it ends, whether it succeeds or fails, and a thrown error becomes
/// a failure to show.
mixin ProjectActions<T> on Notifier<T> {
  /// The open project, or null.
  String? get projectPath;

  /// Runs [action] on the open project with the state marked busy by
  /// [busy], turning a thrown error into a failure saying it failed to
  /// [failedAction], such as `wire the app`; null when no project is open.
  @protected
  Future<ActionOutcome?> runAction(
    String failedAction,
    T Function(T state, bool busy) busy,
    Future<ActionOutcome?> Function(String projectPath) action,
  ) async {
    final path = projectPath;
    if (path == null) return null;
    // The ref of this build: unmounted once disposed or built again, for
    // another project
    final built = ref;
    updateState((state) => busy(state, true));
    try {
      return await action(path);
    } catch (e) {
      return ActionOutcome.failure(ReadableError.failed(failedAction, e));
    } finally {
      if (built.mounted) updateState((state) => busy(state, false));
    }
  }

  /// Applies [change] to the state, unless the notifier was disposed while
  /// an action was pending.
  @protected
  void updateState(T Function(T state) change) {
    if (ref.mounted) state = change(state);
  }
}
