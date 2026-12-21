/// A package an app's pubspec.yaml declares that nothing of the project
/// uses: no Dart file imports or exports it, no tool runs it, it bundles
/// no files the app loads by path and, as a plugin, no native library.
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

  /// Whether it is a Flutter plugin, one bundling no native library, its
  /// native code only answering its own Dart API, which nothing calls.
  final bool isPlugin;

  /// Why it is dead, in a sentence.
  String get reason => isPlugin
      ? 'No file of the project imports it, and its native code bundles '
            'no library: it only answers its own Dart API'
      : 'No file of the project imports it, and no tool runs it';
}
