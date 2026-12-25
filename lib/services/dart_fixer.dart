import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:logging/logging.dart';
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

  static final Logger _logger = Logger('DartFixer');

  /// A file line of `dart fix --apply`'s report: a Dart path, unindented.
  static final RegExp _fixedFile = RegExp(
    r'^(\S.*\.dart)\s*$',
    multiLine: true,
  );

  /// The name `dart fix` gives the prefix of an import it adds, such as
  /// `prefix0` in `import 'package:app/a.dart' as prefix0;`.
  static final RegExp _generatedPrefix = RegExp(r'^prefix\d+$');

  /// A code line of `dart fix --dry-run`'s report, under its file:
  /// `  extraneous_modifier - 3 fixes`.
  static final RegExp _fixableCode = RegExp(
    r'^\s+(\w+) - \d+ fix(?:es)?\s*$',
    multiLine: true,
  );

  /// The diagnostic codes `dart fix --dry-run` printed [report] proposes
  /// fixes for, in any file.
  static Set<String> fixableCodesIn(String report) => {
    for (final match in _fixableCode.allMatches(report)) match.group(1)!,
  };

  /// The diagnostic codes `dart fix` can fix in the project at
  /// [projectPath] now, read from a dry run changing nothing; null when
  /// the dry run fails, or when [stop] completes first and stops it.
  Future<Set<String>?> fixableCodes(
    String projectPath, {
    Future<void>? stop,
  }) async {
    final result = await _runner.runUntil(
      await _dart(),
      [DataKeys.fix, '--dry-run'],
      workingDirectory: projectPath,
      stop: stop,
    );
    if (result.exitCode != 0) {
      _logger.info(
        '${QualityStrings.dartFixDryRunFailed}: ${'${result.stderr}'.trim()}',
      );
      return null;
    }
    return fixableCodesIn('${result.stdout}');
  }

  /// The arguments of `dart fix` applying the fixes of [codes] to the
  /// file or folder [target], the working folder when not given.
  static List<String> applyArguments(
    Iterable<String> codes, {
    String? target,
  }) => [
    DataKeys.fix,
    '--apply',
    for (final code in codes) '--code=$code',
    ?target,
  ];

  /// Applies `dart fix` for [codes] to the project at [projectPath];
  /// returns the absolute paths of the files it changed, none when
  /// [codes] is empty. Throws with the tool's message when it fails.
  Future<List<String>> apply(String projectPath, Set<String> codes) async {
    // No code is every code to `dart fix`: never run it so
    if (codes.isEmpty) return const [];
    final result = await _runner.runChecked(
      await _dart(),
      applyArguments(codes),
      workingDirectory: projectPath,
      failedAction: QualityStrings.applyDartFix,
    );
    final changed = [
      for (final match in _fixedFile.allMatches('${result.stdout}'))
        p.normalize(p.join(projectPath, match.group(1))),
    ];
    // A monorepo's files belong to their own packages, nested or not;
    // each folder's package and each package's name read once
    final roots = <String, String>{};
    final names = <String, String?>{};
    for (final path in changed) {
      final file = File(path);
      final content = await file.readAsString();
      final folder = p.dirname(path);
      final root = roots[folder] ??= await _packageRootOf(path, projectPath);
      if (!names.containsKey(root)) {
        names[root] = await const ProjectConfigReader().packageName(root);
      }
      final name = names[root];
      final cleaned = withoutSelfImports(
        content,
        path,
        packageRoot: root,
        packageName: name,
      );
      if (cleaned != content) await file.writeAsString(cleaned);
    }
    await _formatter.formatFiles(changed);
    return changed;
  }

  /// The folder of the package holding the file at [path]: the nearest
  /// one above it with a `pubspec.yaml`, [projectPath] when none is
  /// inside the project.
  static Future<String> _packageRootOf(String path, String projectPath) async {
    for (
      var folder = p.dirname(path);
      p.isWithin(projectPath, folder);
      folder = p.dirname(folder)
    ) {
      if (await File(p.join(folder, Pubspec.fileName)).exists()) {
        return folder;
      }
    }
    return projectPath;
  }

  /// [content] of the file at [path], in the package [packageName] at
  /// [packageRoot], without the imports of that same file under a
  /// generated prefix, nor that prefix where it is used: names the file
  /// declares need no import.
  static String withoutSelfImports(
    String content,
    String path, {
    required String packageRoot,
    required String? packageName,
  }) {
    final unit = parseDart(content).unit;
    final edits = <TextEdit>[];
    for (final directive in unit.directives.whereType<ImportDirective>()) {
      final prefix = directive.prefix?.name;
      final uri = directive.uri.stringValue;
      if (prefix == null ||
          uri == null ||
          !_generatedPrefix.hasMatch(prefix) ||
          !_namesFile(uri, path, packageRoot, packageName)) {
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
  /// package [packageName] at [packageRoot], names that file: by its
  /// `package:` URI, which `dart fix` writes with the file's own package,
  /// or relative to its folder; another package's URI names another file.
  static bool _namesFile(
    String uri,
    String path,
    String packageRoot,
    String? packageName,
  ) {
    final named = projectFileOfUri(
      uri,
      from: path,
      projectPath: packageRoot,
      packageName: packageName,
    );
    return named != null && p.equals(named, path);
  }
}
