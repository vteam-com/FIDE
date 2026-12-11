import 'package:fide/constants/app_strings.dart';
import 'package:fide/dialogs/quick_fix_prompts.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/providers/ai_request.dart';
import 'package:fide/providers/coverage_fix_runner.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/widget_services/planned_edit_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// What closes coverage gaps, wherever it is offered: the Coverage views'
/// steps and rows, and the editor caret's light bulb on a line never run.
abstract final class CoverageActions {
  /// The gap of the coverage report [report] the 1-based [line] of the
  /// file at [path] is in, measured as the file is now; null when there
  /// is none.
  static CoverageGap? gapAt(CoverageReport? report, String path, int line) {
    for (final gap
        in report?.fileAt(p.normalize(path))?.gaps ?? const <CoverageGap>[]) {
      if (gap.location.line <= line && line <= gap.lines.last) return gap;
    }
    return null;
  }

  /// Has the AI write the tests running [gap]'s lines in the test
  /// mirroring its file.
  static void writeTest(
    WidgetRef ref,
    CoverageReport report,
    CoverageGap gap,
  ) => ref
      .read(aiRequestsProvider)
      .ask(
        gap.testRequest(
          testPath: ProjectPaths(report.rootPath)
              .mirrorTestOf(gap.location.path),
          rootPath: report.rootPath,
        ),
      );

  /// Closes [gaps], all of [kind], as [kind] says, the one place deciding
  /// it, for the Coverage view's steps and the editor caret alike: unused
  /// code, Remove Dead Code; entry points, Ignore in Coverage; widgets no
  /// test imports, Write Widget Tests; code no test runs, Write Test.
  static Future<void> close(
    BuildContext context,
    WidgetRef ref,
    CoverageReport report,
    CoverageGapKind kind,
    List<CoverageGap> gaps,
  ) async {
    switch (kind) {
      case CoverageGapKind.unused:
        applyQuickFix(context, ref, QuickFix.removeDeadCode);
      case CoverageGapKind.entryPoint:
        await _ignore(context, ref, report, gaps);
      case CoverageGapKind.untestedWidget:
        await _writeWidgetTests(context, ref, report, {
          for (final gap in gaps) gap.location.path,
        });
      case CoverageGapKind.untested:
        for (final gap in gaps) {
          writeTest(ref, report, gap);
        }
    }
  }

  /// Leaves the declarations of [gaps] out of the coverage report, once
  /// the user confirms, Cancel checked before writing.
  static Future<void> _ignore(
    BuildContext context,
    WidgetRef ref,
    CoverageReport report,
    List<CoverageGap> gaps,
  ) {
    final root = report.rootPath;
    final label = CoverageGapKind.entryPoint.actionLabel;
    return _run(context, ref, label, (runner, task) async {
      final names = [
        for (final gap in gaps)
          '${gap.name} in ${p.relative(gap.location.path, from: root)}',
      ].join(', ');
      final confirmed = await task.confirm(
        'Wraps $names in coverage:ignore comments, so coverage reports '
        'leave them out: only the running app calls an entry point.',
        confirmLabel: label,
      );
      if (!confirmed || task.isCancelled) return null;
      return runner.ignore(gaps, task);
    });
  }

  /// Writes a test pumping each widget of [files], once the user
  /// confirms, each file's tests checked to compile, Cancel checked
  /// between files.
  static Future<void> _writeWidgetTests(
    BuildContext context,
    WidgetRef ref,
    CoverageReport report,
    Set<String> files,
  ) {
    final label = CoverageGapKind.untestedWidget.actionLabel;
    return _run(context, ref, label, (runner, task) async {
      final confirmed = await task.confirm(
        'Writes a test pumping each widget of ${files.length.count(AppStrings.fileNoun)} '
        'no test imports, built with sample arguments as its preview is, '
        "checking it builds. The tests go in each file's mirror under "
        'test/.',
        confirmLabel: label,
      );
      if (!confirmed || task.isCancelled) return null;
      return runner.writeWidgetTests(report.rootPath, files, task);
    });
  }

  /// Runs [run] with the open project's [CoverageFixRunner] in the
  /// dialog titled [title], then reads the coverage again and tells how
  /// it went; does nothing without a project.
  static Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    String title,
    Future<ActionOutcome?> Function(CoverageFixRunner runner, BlockingTask task)
    run,
  ) async {
    final runner = ref.read(coverageFixRunnerProvider);
    if (runner == null) return;
    await PlannedEditTask.run(
      context,
      ref,
      title: title,
      refreshed: coverageProvider,
      run: (task) => run(runner, task),
    );
  }
}
