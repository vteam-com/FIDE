import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/widget_test_outcome.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/planned_edits.dart';
import 'package:fide/providers/quick_fix_providers.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/coverage_ignorer.dart';
import 'package:fide/services/source_writer.dart';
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
    reloadWritten: ref.read(openDocumentsProvider.notifier).reloadWritten,
  );
});

/// Closes coverage gaps by code, writing through [PlannedEdits] so no
/// open document loses its unsaved edits: Ignore in Coverage for entry
/// points and Write Widget Tests for the widgets no test imports.
class CoverageFixRunner {
  /// Creates the runner writing through [edits], wrapping declarations
  /// with [ignorer], generating widget tests with [generator], checking
  /// them to compile and tidying them with [writer], and reloading the
  /// files tidied with [reloadWritten].
  CoverageFixRunner({
    required PlannedEdits edits,
    required CoverageIgnorer ignorer,
    required WidgetTestGenerator generator,
    required SourceWriter writer,
    required ReloadWritten reloadWritten,
  }) : this._(edits, ignorer, generator, writer, reloadWritten);

  CoverageFixRunner._(
    this._edits,
    this._ignorer,
    this._generator,
    this._writer,
    this._reloadWritten,
  );

  /// The change named in a compile check of the widget tests.
  static const String _writingWidgetTests = TestStrings.writingWidgetTests;

  final PlannedEdits _edits;

  final WidgetTestGenerator _generator;

  final CoverageIgnorer _ignorer;

  final ReloadWritten _reloadWritten;

  final SourceWriter _writer;

  /// Wraps the declarations of [gaps] in `coverage:ignore` comments, so
  /// the report leaves them out; [task]'s Cancel stops it before it
  /// writes anything.
  Future<ActionOutcome> ignore(List<CoverageGap> gaps, BlockingTask task) =>
      _edits.apply(
        task: task,
        () => _ignorer.plan([
          for (final gap in gaps)
            (path: gap.location.path, line: gap.location.line),
        ]),
        done: (_) => TestStrings.leftEntryPointsOutOfTheCoverage(
          gaps.length.count(AppStrings.entryPointNoun),
        ),
      );

  /// Writes a test pumping each widget of [files], in the project at
  /// [rootPath], each file's tests checked to compile, then drops the
  /// imports they leave unused; [task]'s Cancel, checked between files,
  /// stops it before it writes anything.
  Future<ActionOutcome> writeWidgetTests(
    String rootPath,
    Set<String> files,
    BlockingTask task,
  ) async {
    final outcome = WidgetTestOutcome();
    final result = await _edits.apply(
      task: task,
      () => _planWidgetTests(rootPath, files, task, outcome),
      done: (_) => outcome.summary,
      unchanged: () =>
          '${PlannedEdits.nothingChanged}. ${outcome.summary}'.trim(),
    );
    if (result.succeeded) {
      await _writer.tidy(outcome.written);
      await _reloadWritten(outcome.written);
    }
    return result;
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
