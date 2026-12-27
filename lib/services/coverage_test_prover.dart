import 'dart:async';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/code_mutation.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_test.dart';
import 'package:fide/models/dart_analysis.dart_diagnostic.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/lcov_record.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/coverage_test_brief.dart';
import 'package:fide/services/coverage_test_draft.dart';
import 'package:fide/services/coverage_test_strength.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/source_writer.dart';
import 'package:fide/services/test_runner.dart';
import 'package:path/path.dart' as p;

/// What proving a test came to: the proven test, else the problem to tell
/// the model; both when the test proved misses something.
typedef CoverageTestTrial = ({CoverageTest? test, String problem});

/// Proves the tests written for a coverage gap, whoever wrote them: each
/// compiles, is lint-clean, passes and runs lines never run before, as
/// measured, and what it would not notice is told
/// ([CoverageTestStrength]).
///
/// Until proven a test runs from a trial file beside the project's, deleted
/// after, which stays as it was.
class CoverageTestProver {
  /// Creates the prover checking tests through [_writer] and [_analyzer]
  /// and running them with [_tests]; [_files] writes the trial file.
  const CoverageTestProver({
    required this._writer,
    required this._analyzer,
    required this._tests,
    required this._files,
  });

  /// What the trial file's name ends with.
  static const String trialSuffix = '_fide_trial${ProjectPaths.testSuffix}';

  /// What the analyzer finds of an import a test does without.
  static const Set<String> _needlessImports = {
    DataKeys.unusedImport,
    DataKeys.unnecessaryImport,
  };

  final DartAnalyzer _analyzer;

  final FileContentReader _files;

  final TestRunner _tests;

  final SourceWriter _writer;

  /// Compiles and runs [draft], written for [gap] of the project at
  /// [projectPath] as [brief] asks, then again without the tests that
  /// failed when others passed; [measured] is how the last report measured
  /// the file, each step is told to [onStep], and [cancel] stops it.
  Future<CoverageTestTrial> prove(
    String projectPath,
    CoverageGap gap,
    FileCoverage measured,
    CoverageTestBrief brief,
    CoverageTestDraft draft, {
    required void Function(String step) onStep,
    required AiCancelToken cancel,
  }) async {
    CoverageTestTrial refused(String problem) => (test: null, problem: problem);
    final group = TestStrings.coverageGroup(gap.name);
    final testPath = brief.testPath;
    onStep(TestStrings.checkingTheTest);
    var content = '';
    try {
      final checked = await _writer.checked({
        testPath: draft.addedTo(
          brief.testContent,
          group: group,
          libraryUri: brief.libraryUri,
        ),
      }, TestStrings.writingTheTest);
      content = checked[testPath]!;
    } on Exception catch (error) {
      cancel.throwIfCancelled();
      return refused(
        AiStrings.aiTestDoesNotCompile(ReadableError.describe(error)),
      );
    }
    cancel.throwIfCancelled();
    final trialPath =
        testPath.substring(
          0,
          testPath.length - ProjectPaths.testSuffix.length,
        ) +
        trialSuffix;
    final CoveredTestRun run;
    try {
      await _files.write(trialPath, content);
      final lints = await _lintsLeft(projectPath, trialPath, testPath, cancel);
      cancel.throwIfCancelled();
      if (lints.isNotEmpty) return refused(AiStrings.aiTestHasLints(lints));
      // As the project's lint fixes left it
      content = await _files.readToEdit(trialPath);
      onStep(TestStrings.runningTheTest);
      run = await _tests.runCovered(
        projectPath,
        ProjectPaths(projectPath).relativeOf(trialPath),
        name: group,
        cancelled: cancel.whenCancelled,
      );
    } finally {
      if (await _files.exists(trialPath)) await _files.delete(trialPath);
    }
    cancel.throwIfCancelled();
    if (run.timedOut) return refused(AiStrings.aiTestNeverEnds);
    if (!run.outcome.passed) {
      final log = run.outcome.log.text;
      final problem = AiStrings.aiTestFails(
        log.truncated(AppMetric.aiCoverageFailureChars),
      );
      if (draft.withoutFailed(log) case final passed?) {
        final kept = await prove(
          projectPath,
          gap,
          measured,
          brief,
          passed,
          onStep: onStep,
          cancel: cancel,
        );
        if (kept.test != null) return kept;
      }
      return refused(problem);
    }
    final left = _stillUncovered(projectPath, measured, run.records);
    final missed = [
      for (final line in brief.lines)
        if (left.contains(line)) line,
    ];
    final ran = brief.lines.length - missed.length;
    // Another gap's lines alone are not what was asked for
    if (brief.gapLines.every(missed.contains)) {
      return refused(AiStrings.aiTestRunsNoLine(CoverageTestBrief.notRunMark));
    }
    final unnoticed = await CoverageTestStrength(_tests, _files).unnoticed(
      projectPath,
      libraryPath: measured.path,
      libraryUri: brief.libraryUri,
      lines: brief.lines.toSet().difference(left),
      content: content,
      trialPath: trialPath,
      group: group,
      onStart: () => onStep(TestStrings.checkingTheChecks),
      cancel: cancel,
    );
    return (
      test: CoverageTest.proven(
        path: testPath,
        content: content,
        linesRun: ran,
        linesAsked: brief.lines.length,
        unnoticed: unnoticed,
      ),
      problem: unnoticed.isEmpty
          ? ''
          : AiStrings.aiTestMisses([
              for (final CodeMutation(:line, :before, :after) in unnoticed)
                (line: line, before: before, after: after),
            ]),
    );
  }

  /// What `dart analyze` finds in the trial file at [trialPath] that the
  /// test file at [testPath] doesn't have already, once `dart fix` applied
  /// the fixes it has for them, one `line: message (code)` per line; empty
  /// when it is clean: infos count too, as `flutter analyze` fails a
  /// project's CI on them. [cancel] stops the analysis.
  Future<String> _lintsLeft(
    String projectPath,
    String trialPath,
    String testPath,
    AiCancelToken cancel,
  ) async {
    Future<List<DartDiagnostic>> added() async {
      final analysis = await _analyzer.analyze(
        projectPath,
        stop: cancel.whenCancelled,
      );
      final before = [
        for (final found in analysis.diagnostics)
          if (p.equals(found.path, testPath)) found.code,
      ];
      return [
        for (final found in analysis.diagnostics)
          if (p.equals(found.path, trialPath) && !before.remove(found.code))
            found,
      ];
    }

    var left = await added();
    final needless = {
      for (final lint in left)
        if (_needlessImports.contains(lint.code)) lint.line,
    };
    if (needless.isNotEmpty) {
      await _dropImports(trialPath, needless);
      left = [
        for (final lint in left)
          if (!_needlessImports.contains(lint.code)) lint,
      ];
    }
    final fixed = <String>{};
    // A fix can bring another kind: a type added imports it out of order
    while (left.any((lint) => !fixed.contains(lint.code))) {
      final codes = {for (final lint in left) lint.code};
      await _writer.tidy([trialPath], codes: codes);
      fixed.addAll(codes);
      left = await added();
    }
    return [
      for (final lint in left) '${lint.line}: ${lint.message} (${lint.code})',
    ].join('\n');
  }

  /// Drops the imports on [lines] of the file at [path], at once where
  /// `dart fix` and another analysis take seconds.
  Future<void> _dropImports(String path, Set<int> lines) async {
    final content = await _files.readToEdit(path);
    final unit = parseDart(content).unit;
    await _files.write(
      path,
      TextEdit.applyAll(content, [
        for (final import in unit.directives.whereType<ImportDirective>())
          if (lines.contains(unit.lineInfo.lineAt(import.offset)))
            TextEdit.wholeLines(content, import.offset, import.end),
      ]),
    );
  }

  /// The lines of the file [measured] left uncovered once [records], a
  /// run of the new tests alone, add to what the whole suite ran.
  static Set<int> _stillUncovered(
    String projectPath,
    FileCoverage measured,
    List<LcovRecord> records,
  ) {
    final record = records
        .where(
          (record) => p.equals(p.join(projectPath, record.path), measured.path),
        )
        .firstOrNull;
    if (record == null) return measured.uncoveredLines.toSet();
    return measured
        .withHits(record.lineHits, record.branchHits)
        .uncoveredLines
        .toSet();
  }
}
