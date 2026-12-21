import 'dart:io';

/// Finds a command's file on a given `PATH`, rather than on the app's own.
///
/// `Process.start` looks a bare command name up on the `PATH` FIDE itself
/// inherited, not on the one set in its `environment`: a macOS app opened
/// from the Dock or Finder inherits launchd's minimal `PATH`, so `ollama`
/// (in `/usr/local/bin`) fails to start with "No such file or directory"
/// even though the login shell's `PATH`, set on the process, holds it.
/// [resolve] turns the name into the file's absolute path first.
class ExecutablePath {
  /// The environment variable listing the folders commands are found in.
  static const String pathKey = 'PATH';

  /// What separates the folders of [pathKey] on POSIX systems.
  static const String _separator = ':';

  /// The paths found so far, by `PATH` then command name; misses are not
  /// kept, so a command installed later (Ollama's script) is found then.
  static final Map<String, String> _found = {};

  const ExecutablePath._();

  /// The absolute path of [executable] in the first folder of
  /// [environment]'s [pathKey] holding it; [executable] unchanged when it
  /// names a path already, when [environment] sets no `PATH`, on Windows
  /// (where FIDE sets none) or when no folder holds it, so the launch
  /// fails as it would have.
  static String resolve(String executable, Map<String, String> environment) {
    final path = environment[pathKey];
    if (path == null ||
        Platform.isWindows ||
        executable.contains(Platform.pathSeparator)) {
      return executable;
    }
    final key = '$path$_separator$executable';
    final known = _found[key];
    if (known != null) return known;
    for (final folder in path.split(_separator)) {
      if (folder.isEmpty) continue;
      final candidate = '$folder${Platform.pathSeparator}$executable';
      if (File(candidate).existsSync()) {
        return _found[key] = candidate;
      }
    }
    return executable;
  }
}
