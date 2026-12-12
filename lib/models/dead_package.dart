/// A package an app's pubspec.yaml declares that nothing of the project
/// uses: no Dart file imports or exports it, no tool runs it, and it
/// bundles no files the app loads by path.
class DeadPackage {
  /// Creates the dead package [name], declared at [line] of pubspec.yaml.
  const DeadPackage({
    required this.name,
    required this.line,
    this.isDev = false,
    this.isPlugin = false,
  });

  /// The package's name.
  final String name;

  /// The 1-based line of pubspec.yaml declaring it.
  final int line;

  /// Whether it is a dev dependency.
  final bool isDev;

  /// Whether it is a Flutter plugin, whose native code may be what the
  /// app needs of it, as `sqlite3_flutter_libs` bundles SQLite: only the
  /// user can tell, so it is never removed by code.
  final bool isPlugin;

  /// Whether code may remove it: a plugin is the user's call.
  bool get canRemove => !isPlugin;
}
