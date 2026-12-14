import 'package:path/path.dart' as p;

/// Files a tool writes rather than a person: generated code, the
/// localizations `flutter gen-l10n` writes, coverage reports, the graphs
/// fCheck draws and lock files. Told by path alone.
abstract final class GeneratedFiles {
  /// File name endings of generated code, which no one fixes by hand.
  static const List<String> dartSuffixes = [
    '.g.dart',
    '.freezed.dart',
    '.gr.dart',
    '.mocks.dart',
    '.pb.dart',
  ];

  /// The folder `flutter test --coverage` writes its reports in.
  static const String coverageFolder = 'coverage';

  /// The name of the coverage report `flutter test --coverage` writes in
  /// [coverageFolder].
  static const String lcovName = 'lcov.info';

  /// The extension of the files a package manager writes, such as
  /// `pubspec.lock` and `Podfile.lock`.
  static const String _lockExtension = '.lock';

  /// The start of the names of the graphs fCheck draws, such as
  /// `fcheck_files.svg` and `fcheck.mmd`.
  static const String _fcheckPrefix = 'fcheck';

  /// The extensions of the graphs fCheck draws.
  static const Set<String> _fcheckGraphExtensions = {'.svg', '.mmd', '.puml'};

  /// The folder name holding generated files.
  static const String _generatedFolder = 'generated';

  /// The start of the localizations' file names.
  static const String _localizationsPrefix = 'app_localizations';

  /// Whether the file at [path] is localizations `flutter gen-l10n`
  /// generated, which say nothing of it in their comments.
  static bool isLocalizations(String path) =>
      p.basename(path).startsWith(_localizationsPrefix) ||
      p.split(path).contains(_generatedFolder);

  /// Whether the file at [path], relative to the project, is written by a
  /// tool: generated code or localizations, a coverage report, a graph
  /// fCheck draws or a lock file.
  static bool isWrittenByTool(String path) =>
      dartSuffixes.any(path.endsWith) ||
      isLocalizations(path) ||
      p.split(path).first == coverageFolder ||
      _isFcheckGraph(path) ||
      p.extension(path) == _lockExtension;

  /// Whether [path] names a graph fCheck draws.
  static bool _isFcheckGraph(String path) =>
      p.basename(path).startsWith(_fcheckPrefix) &&
      _fcheckGraphExtensions.contains(p.extension(path));
}
