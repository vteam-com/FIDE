part of 'package_hold.dart';

/// What holds a package back from its latest version.
enum HoldKind {
  /// The `dependency_overrides` pub reads, forcing a version.
  override,

  /// A package of the Flutter SDK, which pins the versions it uses.
  flutterSdk,

  /// Another package's constraint.
  package,

  /// The SDK installed, older than the latest version needs.
  sdk,

  /// The project's own constraint in pubspec.yaml, which an upgrade or an
  /// override moves past.
  project,
}
