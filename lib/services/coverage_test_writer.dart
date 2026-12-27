import 'dart:isolate';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/agent_message.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_test.dart';
import 'package:fide/models/fenced_code.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/coverage_test_brief.dart';
import 'package:fide/services/coverage_test_draft.dart';
import 'package:fide/services/coverage_test_prover.dart';
import 'package:fide/services/value_test_generator.dart';

/// Writes a test running the lines of a coverage gap: code finds what the
/// model needs, the local model writes the test alone, in one reply, and
/// code checks it does nothing a test shouldn't, compiles, is lint-clean,
/// passes and runs lines never run before, as measured; told what is
/// wrong, the model tries again, [AppMetric.aiCoverageTestAttempts] times
/// at most. A proven test still passing once the code is changed
/// ([CoverageTestProver]) is sent back once, and kept if no better comes.
///
/// Code only handing values on is tested by code alone, before the model is
/// asked anything ([ValueTestGenerator]).
///
/// The general agent, given the same gap, searched, read and rewrote
/// files for 10 minutes, and nothing told it, nor the user, whether the
/// lines ran.
class CoverageTestWriter {
  /// Creates the writer asking [_model], proving the tests with [_prover]
  /// on [_operatingSystem], as `Platform.operatingSystem` names it.
  const CoverageTestWriter({
    required this._model,
    required this._prover,
    required this._operatingSystem,
  });

  /// What the model's reply starts with when no fit test can run the
  /// lines.
  static const String _cannot = 'CANNOT:';

  final ChatModel _model;

  final String _operatingSystem;

  final CoverageTestProver _prover;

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
    var kept = await _tryCode(
      projectPath,
      gap,
      measured,
      brief,
      onStep: onStep,
      cancel: cancel,
    );
    if (kept != null && kept.unnoticed.isEmpty) return kept;
    final messages = [
      AgentMessage.system(AiStrings.aiCoverageTestSystem),
      AgentMessage.user(brief.prompt),
    ];
    var problem = '';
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

  /// The proven test code writes of [gap] when its code only hands values
  /// on ([ValueTestGenerator]), in seconds and without the model; null for
  /// any other code, or when that test isn't proven.
  Future<CoverageTest?> _tryCode(
    String projectPath,
    CoverageGap gap,
    FileCoverage measured,
    CoverageTestBrief brief, {
    required void Function(String step) onStep,
    required AiCancelToken cancel,
  }) async {
    final code = await ValueTestGenerator.generateFor(
      projectPath,
      gap.location.path,
      gapLines: brief.gapLines,
      others: brief.lines,
      testPath: brief.testPath,
    );
    final draft = code == null ? null : CoverageTestDraft.read(code);
    if (draft == null) return null;
    cancel.throwIfCancelled();
    final trial = await _prover.prove(
      projectPath,
      gap,
      measured,
      brief,
      draft,
      onStep: onStep,
      cancel: cancel,
    );
    return trial.test;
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
  Future<CoverageTestTrial> _try(
    String projectPath,
    CoverageGap gap,
    FileCoverage measured,
    CoverageTestBrief brief,
    String reply, {
    required void Function(String step) onStep,
    required AiCancelToken cancel,
  }) async {
    CoverageTestTrial refused(String problem) => (test: null, problem: problem);
    if (FencedCode.isCut(reply)) return refused(AiStrings.aiTestIsCut);
    final draft = CoverageTestDraft.read(reply);
    if (draft == null) return refused(AiStrings.aiTestHasNoMain);
    if (draft.problem case final problem?) return refused(problem);
    return _prover.prove(
      projectPath,
      gap,
      measured,
      brief,
      draft.withoutNames([for (final other in measured.gaps) other.name]),
      onStep: onStep,
      cancel: cancel,
    );
  }
}
