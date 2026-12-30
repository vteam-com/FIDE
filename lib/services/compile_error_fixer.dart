import 'dart:async';
import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/compile_error.dart';
import 'package:fide/models/compile_fix_result.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/error_fix.dart';
import 'package:fide/models/fix_stage.dart';
import 'package:fide/models/grouping.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/compile_error_source.dart';
import 'package:fide/services/error_fix_finder.dart';
import 'package:fide/services/file_snapshot.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/git_diffs.dart';
import 'package:fide/services/language_server_errors.dart';
import 'package:fide/services/login_shell_environment.dart';
import 'package:fide/services/moved_file_fix_finder.dart';
import 'package:fide/services/parsed_source_file.dart';
import 'package:fide/services/rename_fix_finder.dart';
import 'package:fide/services/server_fix_finder.dart';
import 'package:path/path.dart' as p;

part 'compile_error_fixer.fix_run.dart';

/// Starts the analysis telling the compile errors of the project at
/// `projectPath`.
typedef CompileErrorSourceStarter = Future<CompileErrorSource> Function(
  String projectPath,
);

/// The finders of the fixes of the project at `projectPath`, the first
/// tried first, some reading what `source` offers.
typedef ErrorFixFinders = List<ErrorFixFinder> Function(
  String projectPath,
  CompileErrorSource source,
);

/// Fixes with code the compile errors having a single right fix: a file
/// moved, a rename left half done, an import, a semicolon, a slip in a
/// name. Each fix is made, then judged by the errors left: one not
/// clearing its error, or adding one it can't have revealed
/// ([ErrorFix.mayReveal]), is undone and never made again.
class CompileErrorFixer {
  /// Creates a fixer reading the errors [_start]'s analysis tells, making
  /// the fixes [_finders] find and formatting the files with [_formatter].
  const CompileErrorFixer({
    required this._start,
    required this._finders,
    required this._formatter,
  });

  /// Creates the fixer of a project's Dart code: reading its errors with a
  /// language server of its own, run by the Dart tool [dart] resolves with
  /// the variables [environment] reads, and its last commit with [git]. A
  /// file moved or a declaration renamed explains an error better than the
  /// server's guesses, so they are looked for first.
  factory CompileErrorFixer.ofDart({
    required DartCommand dart,
    required EnvironmentLoader environment,
    required GitDiffs git,
    required CodeFormatter formatter,
  }) => CompileErrorFixer(
    start: (projectPath) async => LanguageServerErrors.start(
      projectPath,
      dart: await dart(),
      environment: environment,
    ),
    finders: (projectPath, source) => [
      MovedFileFixFinder(projectPath),
      RenameFixFinder(git, projectPath),
      ServerFixFinder(source, projectPath),
    ],
    formatter: formatter,
  );

  final CompileErrorSourceStarter _start;

  final ErrorFixFinders _finders;

  final CodeFormatter _formatter;

  /// Fixes what it can of the project at [projectPath], telling
  /// [onProgress] each step; stopped by [cancel], or failing, it puts every
  /// file back as it was.
  ///
  /// Throws an [AiCancelledException] once cancelled, and a [StateError]
  /// when the analysis can't tell the errors.
  Future<CompileFixResult> fix(
    String projectPath, {
    AiCancelToken? cancel,
    void Function(String step)? onProgress,
  }) async {
    onProgress?.call(QualityStrings.readingCompileErrors);
    final source = await _start(projectPath);
    try {
      final run = _FixRun(
        projectPath,
        source: source,
        finders: _finders(projectPath, source),
        cancel: cancel,
        onProgress: onProgress,
      );
      final result = await run.toEnd();
      await _formatter.formatFiles(result.changedFiles);
      return result;
    } finally {
      source.dispose();
    }
  }
}
