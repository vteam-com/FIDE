import 'dart:io';

import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/process_runner.dart';
import 'package:path/path.dart' as p;

/// Applies `dart fix` to a project for chosen diagnostic codes, then
/// undoes what its bulk fixes get wrong: a type declared in the file it
/// annotates comes with an import of that file under a `prefix0`-style
/// name, which [withoutSelfImports] drops.
class DartFixer {
  /// Creates a fixer running the Dart tool [_dart] resolves through
  /// [_runner], formatting what it changed with [_formatter].
  const DartFixer(this._runner, this._formatter, this._dart);

  final Future<String> Function() _dart;

  final CodeFormatter _formatter;

  final ProcessRunner _runner;

  /// A file line of `dart fix --apply`'s report: a Dart path, unindented.
  static final RegExp _fixedFile = RegExp(
    r'^(\S.*\.dart)\s*$',
    multiLine: true,
  );

  /// An import `dart fix` adds under a generated prefix, such as
  /// `import 'package:app/a.dart' as prefix0;`.
  static final RegExp _prefixedImport = RegExp(
    r'''^import\s+(['"])(?<uri>[^'"]+)\1\s+as\s+(?<prefix>prefix\d+)\s*;[ \t]*\r?\n?''',
    multiLine: true,
  );

  /// Applies `dart fix` for [codes] to the project at [projectPath];
  /// returns the absolute paths of the files it changed. Throws with the
  /// tool's message when it fails.
  Future<List<String>> apply(String projectPath, Set<String> codes) async {
    final result = await _runner.run(await _dart(), [
      'fix',
      '--apply',
      for (final code in codes) '--code=$code',
    ], workingDirectory: projectPath);
    if (result.exitCode != 0) {
      throw Exception('dart fix failed: ${'${result.stderr}'.trim()}');
    }
    final changed = [
      for (final match in _fixedFile.allMatches('${result.stdout}'))
        p.normalize(p.join(projectPath, match.group(1))),
    ];
    for (final path in changed) {
      final file = File(path);
      final content = await file.readAsString();
      final cleaned = withoutSelfImports(content, path);
      if (cleaned != content) await file.writeAsString(cleaned);
    }
    await _formatter.formatFiles(changed);
    return changed;
  }

  /// [content] of the file at [path] without the imports of that same
  /// file under a generated prefix, nor that prefix where it is used:
  /// names the file declares need no import.
  static String withoutSelfImports(String content, String path) {
    var cleaned = content;
    for (final match in _prefixedImport.allMatches(content)) {
      if (!_namesFile(match.namedGroup('uri')!, path)) continue;
      cleaned = cleaned
          .replaceFirst(match.group(0)!, '')
          .replaceAll(RegExp('\\b${match.namedGroup('prefix')}\\.'), '');
    }
    return cleaned;
  }

  /// Whether the import [uri] written in the file at [path] names that
  /// file: by its `package:` URI or relative to its folder.
  static bool _namesFile(String uri, String path) {
    const packageScheme = 'package:';
    if (!uri.startsWith(packageScheme)) {
      return p.equals(p.join(p.dirname(path), uri), path);
    }
    final parts = p.split(path);
    final lib = parts.lastIndexOf('lib');
    if (lib < 0) return false;
    final inLib = uri.substring(uri.indexOf('/') + 1);
    return p.equals(
      path,
      p.joinAll([...parts.take(lib + 1), ...p.posix.split(inLib)]),
    );
  }
}
