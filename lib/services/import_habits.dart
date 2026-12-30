import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';

/// A library as a file imports it: the absolute path of a project's own,
/// else its URI, so a relative and a `package:` import of one library are
/// the same, and the prefix it is given, if any.
typedef ImportedLibrary = ({String library, String? prefix});

/// How the files of a project import the libraries that names come from,
/// telling which of several a name nothing imports is taken from there.
class ImportHabits {
  ImportHabits._(this.names, this._byName, this._all);

  /// The habits of every Dart file of the project at [projectPath] about
  /// [names], read and parsed at once: for an isolate, never the UI's.
  factory ImportHabits.readSync(String projectPath, Set<String> names) {
    final package = ProjectConfigReader.packageNameIn(projectPath);
    final all = <ImportedLibrary, int>{};
    final byName = <String, Map<ImportedLibrary, int>>{};
    for (final path in const ProjectFileWalker().dartFilesSync(projectPath)) {
      final content = ProjectConfigReader.readOrNullSync(path);
      if (content == null) continue;
      final unit = parseDart(content).unit;
      final imported = {
        for (final import in unit.directives.whereType<ImportDirective>())
          if (import.uri.stringValue case final uri?)
            (
              library: libraryOf(
                uri,
                from: path,
                projectPath: projectPath,
                packageName: package,
              ),
              prefix: import.prefix?.name,
            ),
      };
      final written = {
        if (names.any(content.contains))
          for (final token in identifierTokens(unit))
            if (names.contains(token.lexeme)) token.lexeme,
      };
      for (final counts in [
        all,
        for (final name in written) byName[name] ??= {},
      ]) {
        for (final library in imported) {
          counts.update(library, (count) => count + 1, ifAbsent: () => 1);
        }
      }
    }
    return ImportHabits._(names, byName, all);
  }

  /// The names it can tell of.
  final Set<String> names;

  /// How many files import each library, whatever they use.
  final Map<ImportedLibrary, int> _all;

  /// How many of the files writing each name import each library.
  final Map<String, Map<ImportedLibrary, int>> _byName;

  /// What makes the library [uri], as the file at [from] imports it, the
  /// same one as another: see [ImportedLibrary].
  static String libraryOf(
    String uri, {
    required String from,
    required String projectPath,
    required String? packageName,
  }) =>
      projectFileOfUri(
        uri,
        from: from,
        projectPath: projectPath,
        packageName: packageName,
      ) ??
      uri;

  /// The one of [candidates], each declaring or exporting [name], the
  /// project takes it from: the one most files writing [name] import, else
  /// the one most files import; null when none is, or two are as much.
  ImportedLibrary? usual(Iterable<ImportedLibrary> candidates, String name) {
    for (final counts in [_byName[name] ?? const {}, _all]) {
      final ranked = [
        for (final candidate in candidates) (candidate, counts[candidate] ?? 0),
      ]..sort((a, b) => b.$2.compareTo(a.$2));
      if (ranked case [(final first, final most), (_, final next), ...]
          when most > next) {
        return first;
      }
    }
    return null;
  }
}
