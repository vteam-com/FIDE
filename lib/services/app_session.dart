/// A connection to an app `flutter run` runs, which an `AppAttachment`
/// holds while the app does.
abstract interface class AppSession {
  /// Closes the connection, leaving the app running.
  Future<void> dispose();
}
