import 'dart:isolate';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/code_mutation.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/dart_string_literal.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_mutations.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/test_runner.dart';
import 'package:path/path.dart' as p;

/// Tells what a passing test would not notice: each small change to the
/// code it runs is made in a trial copy of the library, which the test
/// then imports instead. The project's own file is never touched.
///
/// Lines run are not lines checked: the AI once proved a draft holds no
/// previews by finding no file named `preview`, a name no file ever has.
class CoverageTestStrength {
  /// Creates the check running tests with [_tests]; [_files] writes the
  /// trial files, deleted after.
  const CoverageTestStrength(this._tests, this._files);

  /// What the trial library's name ends with.
  static const String librarySuffix = '_fide_trial.dart';

  final FileContentReader _files;

  final TestRunner _tests;

  /// The changes to the statements running [lines] of the library at
  /// [libraryPath], imported as [libraryUri], after which the tests of
  /// [group] in [content] still pass, run from [trialPath]: at most
  /// [AppMetric.aiCoverageMutations] are tried. One that doesn't compile,
  /// never ends or whose copy the tests don't run tells nothing. [onStart]
  /// is called once there is a change to try.
  Future<List<CodeMutation>> unnoticed(
    String projectPath, {
    required String libraryPath,
    required String libraryUri,
    required Set<int> lines,
    required String content,
    required String trialPath,
    required String group,
    required void Function() onStart,
    required AiCancelToken cancel,
  }) async {
    final code = await _files.readToEdit(libraryPath);
    final mutations = await Isolate.run(() => CodeMutations.of(code, lines));
    if (mutations.isEmpty) return const [];
    onStart();
    final libraryCopy = _trialOf(libraryPath);
    final paths = ProjectPaths(projectPath);
    final unnoticed = <CodeMutation>[];
    try {
      await _files.write(trialPath, _importing(content, libraryUri));
      for (final mutation in mutations.take(AppMetric.aiCoverageMutations)) {
        cancel.throwIfCancelled();
        await _files.write(
          libraryCopy,
          TextEdit.applyAll(code, [mutation.edit]),
        );
        final run = await _tests.runCovered(
          projectPath,
          paths.relativeOf(trialPath),
          name: group,
          cancelled: cancel.whenCancelled,
          limit: AppDuration.coverageMutationLimit,
        );
        final runsCopy = run.records.any(
          (record) =>
              p.equals(p.join(projectPath, record.path), libraryCopy) &&
              lines.any((line) => (record.lineHits[line] ?? 0) > 0),
        );
        if (!run.timedOut && run.outcome.passed && runsCopy) {
          unnoticed.add(mutation);
        }
      }
    } finally {
      for (final path in [trialPath, libraryCopy]) {
        if (await _files.exists(path)) await _files.delete(path);
      }
    }
    cancel.throwIfCancelled();
    return unnoticed;
  }

  /// [content], a test file's, importing the trial copy of [libraryUri].
  static String _importing(String content, String libraryUri) =>
      TextEdit.applyAll(content, [
        for (final import in parseDart(
          content,
        ).unit.directives.whereType<ImportDirective>())
          if (import.uri.stringValue == libraryUri)
            TextEdit(
              import.uri.offset,
              import.uri.length,
              DartStringLiteral.quote(_trialOf(libraryUri)),
            ),
      ]);

  /// The trial copy of [library], a path or a URI.
  static String _trialOf(String library) =>
      '${p.withoutExtension(library)}$librarySuffix';
}
