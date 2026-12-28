import 'dart:async';
import 'dart:io';

import 'package:fide/services/app_session.dart';
import 'package:fide/services/generations.dart';
import 'package:fide/services/subscriptions.dart';
import 'package:logging/logging.dart';

/// Holds the one [AppSession] of a debugger, inspector or monitor: each
/// attach closes the session before, and one a newer attach superseded is
/// closed as soon as it connects, so an app stopping while another starts
/// leaves nothing attached to it.
class AppAttachment<T extends AppSession> {
  /// Creates an attachment holding no session, failures logged to
  /// [_logger] and [_onClosing] called as a session starts to close, to
  /// drop what was read from it.
  AppAttachment(this._logger, this._onClosing);

  final Logger _logger;

  final void Function() _onClosing;

  /// Superseded by each attach and by [dispose].
  final Generations _attaches = Generations();

  final List<StreamSubscription<Object?>> _subscriptions = [];

  T? _session;

  /// The session attached; null when none is.
  T? get session => _session;

  /// Closes the session held, calls [onDetached], then holds the one
  /// [connect] connects, listened to by [listen], and calls [onAttached]
  /// at once; holds none when [connect] has no app to connect to, the app
  /// can't be reached, or a newer attach superseded this one.
  Future<void> attach({
    required void Function() onDetached,
    required Future<T>? Function() connect,
    required List<StreamSubscription<Object?>> Function(T session) listen,
    required FutureOr<void> Function(T session) onAttached,
  }) async {
    final attach = _attaches.start();
    await _close();
    if (!_attaches.holds(attach)) return;
    onDetached();
    final T? session;
    try {
      session = await connect();
    } on IOException catch (e) {
      _logger.warning('Not attached: $e');
      return;
    }
    if (session == null) return;
    if (!_attaches.holds(attach)) {
      await session.dispose();
      return;
    }
    _session = session;
    _subscriptions.addAll(listen(session));
    await onAttached(session);
  }

  /// Closes the session held and drops the one connecting, if any.
  Future<void> dispose() {
    _attaches.supersede();
    return _close();
  }

  /// Closes the session held.
  Future<void> _close() async {
    final session = _session;
    _session = null;
    _onClosing();
    await _subscriptions.cancelAll();
    await session?.dispose();
  }
}
