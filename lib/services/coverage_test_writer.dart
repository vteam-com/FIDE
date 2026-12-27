import 'dart:async';
import 'dart:isolate';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/agent_message.dart';
import 'package:fide/models/code_mutation.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_test.dart';
import 'package:fide/models/dart_analysis.dart_diagnostic.dart';
import 'package:fide/models/fenced_code.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/lcov_record.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/readable_error.dart';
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

/// Writes a test running the lines of a coverage gap: code finds what the
/// model needs, the local model writes the test alone, in one reply, and
/// code checks it does nothing a test shouldn't, compiles, is lint-clean,
/// passes and runs lines never run before, as measured; told what is
/// wrong, the model tries again, [AppMetric.aiCoverageTestAttempts] times
/// at most. A proven test still passing once the code is changed
/// ([CoverageTestStrength]) is sent back once, and kept if no better comes.
///
/// A test is only proposed once proven: until then it runs from a trial
/// file beside the project's, deleted after, which stays as it was.
///
/// The general agent, given the same gap, searched, read and rewrote
/// files for 10 minutes, and nothing told it, nor the user, whether the
/// lines ran.
class CoverageTestWriter {
  /// Creates the writer asking [_model], checking what it wrote through
  /// [_writer] and [_analyzer] and running it with [_tests] on
  /// [_operatingSystem], as `Platform.operatingSystem` names it; [_files]
  /// writes the trial file.
  const CoverageTestWriter({
    required this._model,
    required this._writer,
    required this._analyzer,
    required this._tests,
    required this._files,
    required this._operatingSystem,
  });

  /// What the trial file's name ends with.
  static const String trialSuffix = '_fide_trial${ProjectPaths.testSuffix}';

  /// What the model's reply starts with when no fit test can run the
  /// lines.
  static const String _cannot = 'CANNOT:';

  final DartAnalyzer _analyzer;

  final FileContentReader _files;

  final ChatModel _model;

  final String _operatingSystem;

  final TestRunner _tests;

  final SourceWriter _writer;

  /// The test running lines of [gap], in the project at [projectPath],
  /// whose file the last report measured as [measured], or why there is
  /// none; each step is told to [onStep], and [cancel] stops it. Nothing
  /// is left written.
  ///
  /// Throws an [AiServiceException] when the model can't be reached, and
  /// an [AiCancelledException] once cancelled.
  Future<CoverageTest> write(
    String projectPath,
    CoverageGap gap,
    FileCoverage measured, {
    required void Function(String step) onStep,
    required AiCancelToken cancel,
  }) async {
    final operatingSystem = _operatingSystem;
    final brief = await Isolate.run(
      () => CoverageTestBrief.of(
        projectPath,
        gap,
        operatingSystem: operatingSystem,
        others: [
          for (final other in measured.gaps)
            if (other.kind == gap.kind &&
                other.location.line != gap.location.line)
              other,
        ],
      ),
    );
    if (brief.gapLines.isEmpty) {
      return CoverageTest.none(
        TestStrings.linesRunElsewhere(gap.ranges),
        isElsewhere: true,
      );
    }
    final messages = [
      AgentMessage.system(AiStrings.aiCoverageTestSystem),
      AgentMessage.user(brief.prompt),
    ];
    var problem = '';
    CoverageTest? kept;
    final watch = Stopwatch()..start();
    for (var tried = 1; tried <= AppMetric.aiCoverageTestAttempts; tried++) {
      cancel.throwIfCancelled();
      if (watch.elapsed > AppDuration.coverageTestBudget) break;
      onStep(TestStrings.writingTestAttempt(gap.name, tried));
      final AgentMessage reply;
      try {
        reply = await _ask(messages, cancel);
      } on AiServiceException {
        // A proven test isn't lost to a model failing to better it
        if (kept != null) return kept;
        rethrow;
      }
      final text = reply.content.trim();
      if (text.startsWith(_cannot)) {
        if (kept != null) return kept;
        return CoverageTest.none(
          TestStrings.noFitTest(text.substring(_cannot.length).trim()),
        );
      }
      final trial = await _try(
        projectPath,
        gap,
        measured,
        brief,
        text,
        onStep: onStep,
        cancel: cancel,
      );
      if (trial.test case final test?) {
        if (test.unnoticed.isEmpty) return test;
        if (kept != null) {
          return test.unnoticed.length < kept.unnoticed.length ? test : kept;
        }
        kept = test;
      }
      problem = trial.problem;
      messages
        ..add(reply)
        ..add(AgentMessage.user(AiStrings.aiCoverageTestRetry(problem)));
    }
    return kept ?? CoverageTest.none(TestStrings.noTestKept(problem));
  }

  /// The model's reply to [messages], offered no tool, as everything it
  /// needs is in them.
  Future<AgentMessage> _ask(
    List<AgentMessage> messages,
    AiCancelToken cancel,
  ) async => AgentMessage.reply(
    await _model.chat(
      [for (final message in messages) message.toJson()],
      const [],
      cancel: cancel,
      maxTokens: AppMetric.aiCoverageTestMaxTokens,
    ),
  );

  /// Checks and runs the test [reply] holds: the proven test, else the
  /// problem to tell the model.
  Future<({CoverageTest? test, String problem})> _try(
    String projectPath,
    CoverageGap gap,
    FileCoverage measured,
    CoverageTestBrief brief,
    String reply, {
    required void Function(String step) onStep,
    required AiCancelToken cancel,
  }) async {
    ({CoverageTest? test, String problem}) refused(String problem) =>
        (test: null, problem: problem);
    if (FencedCode.isCut(reply)) return refused(AiStrings.aiTestIsCut);
    final draft = CoverageTestDraft.read(reply);
    if (draft == null) return refused(AiStrings.aiTestHasNoMain);
    if (draft.problem case final problem?) return refused(problem);
    return _prove(
      projectPath,
      gap,
      measured,
      brief,
      draft.withoutNames([for (final other in measured.gaps) other.name]),
      onStep: onStep,
      cancel: cancel,
    );
  }

  /// Compiles and runs [draft], then again without the tests that failed
  /// when others passed: the proven test, else the problem to tell the
  /// model.
  Future<({CoverageTest? test, String problem})> _prove(
    String projectPath,
    CoverageGap gap,
    FileCoverage measured,
    CoverageTestBrief brief,
    CoverageTestDraft draft, {
    required void Function(String step) onStep,
    required AiCancelToken cancel,
  }) async {
    ({CoverageTest? test, String problem}) refused(String problem) =>
        (test: null, problem: problem);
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
        final kept = await _prove(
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
