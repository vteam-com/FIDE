import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/text_edit.dart';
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

  /// The name `dart fix` gives the prefix of an import it adds, such as
  /// `prefix0` in `import 'package:app/a.dart' as prefix0;`.
  static final RegExp _generatedPrefix = RegExp(r'^prefix\d+$');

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
      final cleaned = withoutSelfImports(
        content,
        path,
        projectPath: projectPath,
      );
      if (cleaned != content) await file.writeAsString(cleaned);
    }
    await _formatter.formatFiles(changed);
    return changed;
  }

  /// [content] of the file at [path], in the project at [projectPath],
  /// without the imports of that same file under a generated prefix, nor
  /// that prefix where it is used: names the file declares need no import.
  static String withoutSelfImports(
    String content,
    String path, {
    required String projectPath,
  }) {
    final unit = parseDart(content).unit;
    final edits = <TextEdit>[];
    for (final directive in unit.directives.whereType<ImportDirective>()) {
      final prefix = directive.prefix?.name;
      final uri = directive.uri.stringValue;
      if (prefix == null ||
          uri == null ||
          !_generatedPrefix.hasMatch(prefix) ||
          !_namesFile(uri, path, projectPath)) {
        continue;
      }
      edits.add(TextEdit.wholeLines(content, directive.offset, directive.end));
      // Each `prefix0.` naming what the file declares
      for (
        Token? token = directive.endToken.next;
        token != null && !token.isEof;
        token = token.next
      ) {
        if (token.type == TokenType.IDENTIFIER &&
            token.lexeme == prefix &&
            token.next?.type == TokenType.PERIOD) {
          edits.add(TextEdit.remove(token.offset, token.next!.end));
        }
      }
    }
    return TextEdit.applyAll(content, edits);
  }

  /// Whether the import [uri] written in the file at [path], in the
  /// project at [projectPath], names that file: by its `package:` URI,
  /// which `dart fix` writes with the project's own package, or relative
  /// to its folder.
  static bool _namesFile(String uri, String path, String projectPath) {
    final named = projectFileOfUri(
      uri,
      from: path,
      projectPath: projectPath,
      packageName: packageOfUri(uri),
    );
    return named != null && p.equals(named, path);
  }
}
