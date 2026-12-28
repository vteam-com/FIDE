import 'dart:async';

/// Ends subscriptions kept together.
extension Subscriptions on List<StreamSubscription<Object?>> {
  /// Cancels every subscription and empties the list, before any wait, so
  /// another call meanwhile finds none to cancel again.
  Future<void> cancelAll() async {
    final all = [...this];
    clear();
    for (final subscription in all) {
      await subscription.cancel();
    }
  }
}
