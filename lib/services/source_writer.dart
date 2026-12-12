import 'dart:io';

import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/compile_checker.dart';
import 'package:fide/services/dart_fixer.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:path/path.dart' as p;

/// Writes Dart files a fix made by code once they compile: formats them,
/// checks they give no file more compile errors than it has now, writes
/// them, then drops the imports they left unused with `dart fix` and
/// formats them again.
class SourceWriter {
  /// Creates the writer checking through [_finder], formatting through
  /// [_formatter] and running `dart fix` through [_runner] with the Dart
  /// tool [_dart] resolves.
  const SourceWriter(this._finder, this._formatter, this._runner, this._dart);

  final Future<String> Function() _dart;

  final CompileChecker _finder;

  final CodeFormatter _formatter;

  final ProcessRunner _runner;

  /// The diagnostic code of an import nothing uses.
  static const String _unusedImport = 'unused_import';

  /// [contents], by absolute path, formatted, once they compile no worse
  /// than the files do now; throws, saying what breaks, naming the change
  /// [action], such as `Removing dead code`.
  Future<Map<String, String>> checked(
    Map<String, String> contents,
    String action,
  ) async {
    final formatted = await _formatter.formatAllOrKeep(contents);
    if (formatted.isNotEmpty) await _finder.checkCompiles(formatted, action);
    return formatted;
  }

  /// Writes [contents], by absolute path, as [checked] returned them,
  /// then drops the imports they leave unused and formats them again.
  Future<void> write(Map<String, String> contents) async {
    for (final MapEntry(key: path, value: content) in contents.entries) {
      await const FileContentReader().write(path, content);
    }
    await tidy(contents.keys);
  }

  /// Drops the imports the files at [paths], absolute, written as
  /// [checked] returned them, leave unused, or applies every fix of
  /// [codes] (every fix the project's lints offer when empty), and
  /// formats them again; a path may name a folder.
  Future<void> tidy(
    Iterable<String> paths, {
    Set<String> codes = const {_unusedImport},
  }) async {
    final dart = await _dart();
    for (final path in paths) {
      await _runner.run(
        dart,
        DartFixer.applyArguments(codes, target: path),
        workingDirectory: p.dirname(path),
      );
    }
    // dart fix leaves the line an import took blank
    await _formatter.formatFiles([
      for (final path in paths)
        if (FileSystemEntity.isDirectorySync(path))
          ...const ProjectFileWalker().dartFilesSync(path)
        else
          path,
    ]);
  }
}
