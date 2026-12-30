import 'dart:isolate';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/compile_error.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/error_fix.dart';
import 'package:fide/models/fix_stage.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/error_fix_finder.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:path/path.dart' as p;

/// Points the imports of a Dart file moved to another folder, nothing left
/// where they look for it, at the project's one file of that name.
class MovedFileFixFinder implements ErrorFixFinder {
  /// Creates the finder of the project at [_projectPath].
  const MovedFileFixFinder(this._projectPath);

  /// The error of a directive naming a file that isn't there.
  static const String _missingFile = 'uri_does_not_exist';

  final String _projectPath;

  @override
  Future<List<ErrorFix>> fixesOf(
    List<CompileError> errors, {
    AiCancelToken? cancel,
  }) async {
    final missing = [
      for (final error in errors)
        if (error.code == _missingFile) error,
    ];
    if (missing.isEmpty) return const [];
    final root = _projectPath;
    final files = await Isolate.run(
      () => const ProjectFileWalker().dartFilesSync(root),
    );
    final package = await const ProjectConfigReader().packageName(root);
    return [
      for (final error in missing)
        if (_movedUri(error, files, package) case final uri?)
          ErrorFix(
            error,
            stage: FixStage.imports,
            title: QualityStrings.changedName(_uriOf(error), uri),
            edits: {
              error.path: [
                TextEdit(error.offset + _quote, _uriOf(error).length, uri),
              ],
            },
          ),
    ];
  }

  /// The quote a directive's URI starts and ends with.
  static const int _quote = 1;

  /// The URI [error] is on, without its quotes.
  static String _uriOf(CompileError error) =>
      error.subject.substring(_quote, error.subject.length - _quote);

  /// The URI of the only one of [files] named as the one [error] looks
  /// for, written as the project [package] names it there, a relative one
  /// kept relative; null when none is, or several.
  String? _movedUri(CompileError error, List<String> files, String? package) {
    final uri = _uriOf(error);
    final isRelative = Uri.tryParse(uri)?.hasScheme == false;
    // Another package's file isn't one of the project's moved
    if (!isRelative && packageOfUri(uri) != package) return null;
    final named = [
      for (final file in files)
        if (p.basename(file) == p.url.basename(uri)) file,
    ];
    if (named.length != 1) return null;
    final file = named.single;
    if (isRelative) return relativeUriOf(file, from: error.path);
    final lib = ProjectPaths(_projectPath).libDir;
    return package == null || !p.isWithin(lib, file)
        ? null
        : packageUriOf(package, p.relative(file, from: lib));
  }
}
