/// What the app debugged did, as a debug session reports it: it paused
/// for a reason, or runs again.
class DebugEvent {
  /// The app paused for [reason], such as `Paused on breakpoint`.
  const DebugEvent.paused(String this.reason);

  /// The app runs again.
  const DebugEvent.resumed() : reason = null;

  /// Why the app paused; null when it runs again.
  final String? reason;
}
