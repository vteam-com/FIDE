import 'dart:isolate';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_test.dart';
import 'package:fide/models/lcov_record.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/widget_test_outcome.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/planned_edits.dart';
import 'package:fide/providers/quick_fix_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/coverage_ignorer.dart';
import 'package:fide/services/coverage_test_prover.dart';
import 'package:fide/services/coverage_test_writer.dart';
import 'package:fide/services/coverage_updater.dart';
import 'package:fide/services/source_writer.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/services/widget_test_generator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [CoverageFixRunner] closing the open project's coverage
/// gaps by code; null while no project is open.
final coverageFixRunnerProvider = Provider<CoverageFixRunner?>((ref) {
  final writer = ref.watch(sourceWriterProvider);
  if (writer == null) return null;
  return CoverageFixRunner(
    edits: ref.read(plannedEditsProvider),
    ignorer: ref.read(coverageIgnorerProvider),
    generator: ref.read(widgetTestGeneratorProvider),
    writer: writer,
    tests: CoverageTestWriter(
      model: ref.watch(chatModelProvider),
      prover: CoverageTestProver(
        writer: writer,
        analyzer: ref.watch(dartAnalyzerProvider),
        tests: ref.watch(testRunnerProvider),
        files: ref.watch(fileContentReaderProvider),
      ),
      operatingSystem: ref.watch(hostOperatingSystemProvider),
    ),
    testRunner: ref.watch(testRunnerProvider),
    reloadWritten: ref.read(openDocumentsProvider.notifier).reloadWritten,
  );
});

/// Closes coverage gaps by code, writing through [PlannedEdits] so no
/// open document loses its unsaved edits: Ignore in Coverage for entry
/// points, Write Widget Tests for the widgets no test imports and Write
/// Test for the code no test runs, whose test code writes when it can,
/// else the AI.
///
/// What each changes shows in the coverage report at once, without a full
/// run ([CoverageUpdater]): what the tests written ran is added to it,
/// and a file whose entry point is left out keeps its other lines' hits.
class CoverageFixRunner {
  /// Creates the runner writing through [edits], wrapping declarations
  /// with [ignorer], generating widget tests with [generator], checking
  /// them to compile and tidying them with [writer], measuring them with
  /// [testRunner], having the AI write other tests through [tests], and
  /// reloading the files tidied with [reloadWritten].
  CoverageFixRunner({
    required PlannedEdits edits,
    required CoverageIgnorer ignorer,
    required WidgetTestGenerator generator,
    required SourceWriter writer,
    required CoverageTestWriter tests,
    required TestRunner testRunner,
    required ReloadWritten reloadWritten,
  }) : this._(
         edits,
         ignorer,
         generator,
         writer,
         tests,
         testRunner,
         reloadWritten,
       );

  CoverageFixRunner._(
    this._edits,
    this._ignorer,
    this._generator,
    this._writer,
    this._tests,
    this._testRunner,
    this._reloadWritten,
  );

  /// The change named in a compile check of the widget tests.
  static const String _writingWidgetTests = TestStrings.writingWidgetTests;

  final PlannedEdits _edits;

  final WidgetTestGenerator _generator;

  final CoverageIgnorer _ignorer;

  final ReloadWritten _reloadWritten;

  final TestRunner _testRunner;

  final CoverageTestWriter _tests;

  final SourceWriter _writer;

  /// Wraps the declarations of [gaps], in [report], in `coverage:ignore`
  /// comments, so the report leaves them out; [task]'s Cancel stops it
  /// before it writes anything.
  Future<ActionOutcome> ignore(
    CoverageReport report,
    List<CoverageGap> gaps,
    BlockingTask task,
  ) async {
    var plan = const <String, CoverageIgnorePlan>{};
    final result = await _edits.apply(
      task: task,
      () async {
        plan = await _ignorer.plan([
          for (final gap in gaps)
            (path: gap.location.path, line: gap.location.line),
        ]);
        return {
          for (final MapEntry(key: path, value: file) in plan.entries)
            path: file.content,
        };
      },
      done: (_) => TestStrings.leftEntryPointsOutOfTheCoverage(
        gaps.length.count(AppStrings.entryPointNoun),
      ),
    );
    if (!result.succeeded) return result;
    // The same code on other lines: what ran of it still did
    return _updated(result, report, [
      for (final MapEntry(key: path, value: file) in plan.entries)
        if (report.fileAt(path) case final measured?)
          measured.record.movedTo(file.moved),
    ], replaced: plan.keys.toSet());
  }

  /// Writes a test pumping each widget of [files], in [report], each
  /// file's tests checked to compile, then drops the imports they leave
  /// unused and runs them, adding what they ran to the report; [task]'s
  /// Cancel, checked between files, stops it before it writes anything,
  /// then only stops the run.
  Future<ActionOutcome> writeWidgetTests(
    CoverageReport report,
    Set<String> files,
    BlockingTask task,
  ) async {
    final rootPath = report.rootPath;
    final outcome = WidgetTestOutcome();
    final result = await _edits.apply(
      task: task,
      () => _planWidgetTests(rootPath, files, task, outcome),
      done: (_) => outcome.summary,
      unchanged: () =>
          '${PlannedEdits.nothingChanged}. ${outcome.summary}'.trim(),
    );
    if (!result.succeeded) return result;
    await _writer.tidy(outcome.written);
    await _reloadWritten(outcome.written);
    task.report(TestStrings.measuringTheTests);
    final run = await _testRunner.runCovered(
      rootPath,
      outcome.written.map(ProjectPaths(rootPath).relativeOf).toList(),
      cancelled: task.cancelToken.whenCancelled,
      // As many files as there are: Cancel stops it
      limit: null,
    );
    if (!task.isCancelled) outcome.hasFailures = !run.outcome.passed;
    return _updated(
      ActionOutcome.success(outcome.summary),
      report,
      run.records,
    );
  }

  /// Has the AI write a test running lines of the first of [gaps], in
  /// [report], this computer's tests can run, and adds it to the test
  /// mirroring its file once it passed and ran some of them, as measured,
  /// then adds what it ran to the report; each step is told to [onStep],
  /// and [cancel] stops it before it writes anything. The outcome says
  /// which lines run, or why there is no test.
  Future<ActionOutcome> writeTest(
    CoverageReport report,
    List<CoverageGap> gaps, {
    required void Function(String step) onStep,
    required AiCancelToken cancel,
  }) async {
    var test = const CoverageTest.none(TestStrings.noGapToTest);
    final result = await _edits.apply(
      () async {
        for (final gap in gaps) {
          final measured = report.fileAt(gap.location.path);
          if (measured == null) continue;
          test = await _tests.write(
            report.rootPath,
            gap,
            measured,
            onStep: onStep,
            cancel: cancel,
          );
          if (!test.isElsewhere) break;
        }
        cancel.throwIfCancelled();
        return test.contents;
      },
      done: (_) => test.summary,
      unchanged: () => '${PlannedEdits.nothingChanged}. ${test.summary}',
    );
    if (!result.succeeded) return result;
    final written = test.contents.keys;
    await _writer.tidy(written);
    await _reloadWritten(written);
    return _updated(result, report, test.records);
  }

  /// [outcome], once [records], what a run measured or the code left
  /// ran, are in the project's coverage report, in place of its records of
  /// [replaced], else added; telling the coverage they change of the
  /// files of [report] and of the project.
  static Future<ActionOutcome> _updated(
    ActionOutcome outcome,
    CoverageReport report,
    List<LcovRecord> records, {
    Set<String> replaced = const {},
  }) async {
    final rootPath = report.rootPath;
    final at = DateTime.now();
    await Isolate.run(
      () => replaced.isEmpty
          ? CoverageUpdater.add(rootPath, records)
          : CoverageUpdater.replace(rootPath, records, files: replaced, at: at),
    );
    return ActionOutcome.success(
      outcome.message,
      changes: report.changesTo(
        report.withRecords(records, replaced: replaced),
      ),
    );
  }

  /// The test files pumping the widgets of [files], checked to compile,
  /// by absolute path, tallied in [outcome].
  Future<Map<String, String>> _planWidgetTests(
    String rootPath,
    Set<String> files,
    BlockingTask task,
    WidgetTestOutcome outcome,
  ) async {
    final planned = <String, String>{};
    for (final path in files) {
      task.cancelToken.throwIfCancelled();
      final shown = ProjectPaths(rootPath).relativeOf(path);
      task.report(TestStrings.writingTheTestsOfShown(shown));
      final generation = await _generator.generateFile(
        projectPath: rootPath,
        path: path,
      );
      outcome.skipped.addAll([
        for (final skip in generation.skipped)
          TestStrings.widgetNoSampleOfType(skip.widget, skip.type),
      ]);
      if (generation.added.isEmpty) continue;
      try {
        planned.addAll(
          await _writer.checked({
            generation.path: generation.content,
          }, _writingWidgetTests),
        );
        outcome.written.add(generation.path);
        outcome.widgets += generation.added.length;
      } on Object catch (error) {
        outcome.failed.add('$shown: ${ReadableError.describe(error)}');
      }
    }
    return planned;
  }
}
