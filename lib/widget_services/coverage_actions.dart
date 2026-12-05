import 'dart:io';

import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/models/widget_test_outcome.dart';
import 'package:fide/providers/ai_request.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/services/coverage_ignorer.dart';
import 'package:fide/services/widget_test_generator.dart';
import 'package:fide/widgets/blocking_task_dialog.dart';
import 'package:fide/widgets/message_box.dart';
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
    for (final gap in report?.fileAt(p.normalize(path))?.gaps ?? const []) {
      if (gap.line <= line && line <= gap.lines.last) return gap;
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
          testPath: ProjectPaths(report.rootPath).mirrorTestOf(gap.path),
          rootPath: report.rootPath,
        ),
      );

  /// Leaves the declarations of [gaps] out of the coverage report, once
  /// the user confirms, the files written one at a time with Cancel
  /// checked before each.
  static Future<void> ignore(
    BuildContext context,
    WidgetRef ref,
    CoverageReport report,
    List<CoverageGap> gaps,
  ) async {
    final root = report.rootPath;
    final label = CoverageGapKind.entryPoint.actionLabel;
    final written = await BlockingTaskDialog.run<List<String>>(
      context,
      title: label,
      step: 'Planning…',
      run: (task) async {
        final names = [
          for (final gap in gaps)
            '${gap.name} in ${p.relative(gap.path, from: root)}',
        ].join(', ');
        final confirmed = await task.confirm(
          'Wraps $names in coverage:ignore comments, so coverage reports '
          'leave them out: only the running app calls an entry point.',
          confirmLabel: label,
        );
        if (!confirmed || task.isCancelled) return const [];
        final planned = const CoverageIgnorer().plan([
          for (final gap in gaps) (path: gap.path, line: gap.line),
        ]);
        final done = <String>[];
        for (final MapEntry(key: path, value: content) in planned.entries) {
          if (task.isCancelled) break;
          task.report('Writing ${p.relative(path, from: root)}…');
          File(path).writeAsStringSync(content);
          done.add(path);
        }
        return done;
      },
    );
    if (!context.mounted) return;
    await _reportWritten(
      context,
      ref,
      written,
      'Left ${gaps.length.count('entry point')} out of the coverage report',
    );
  }

  /// Writes a test pumping each widget of [files], once the user
  /// confirms, each file's tests checked to compile and written with
  /// Cancel checked before each.
  static Future<void> writeWidgetTests(
    BuildContext context,
    WidgetRef ref,
    CoverageReport report,
    Set<String> files,
  ) async {
    final writer = ref.read(sourceWriterProvider);
    if (writer == null) return;
    final root = report.rootPath;
    final label = CoverageGapKind.untestedWidget.actionLabel;
    final outcome = await BlockingTaskDialog.run<WidgetTestOutcome>(
      context,
      title: label,
      step: 'Planning…',
      run: (task) async {
        final confirmed = await task.confirm(
          'Writes a test pumping each widget of ${files.length.count('file')} '
          'no test imports, built with sample arguments as its preview is, '
          "checking it builds. The tests go in each file's mirror under "
          'test/.',
          confirmLabel: label,
        );
        final outcome = WidgetTestOutcome();
        if (!confirmed) return outcome;
        for (final path in files) {
          if (task.isCancelled) break;
          final shown = p.relative(path, from: root);
          task.report('Writing the tests of $shown…');
          final generation = await const WidgetTestGenerator().generateFile(
            projectPath: root,
            path: path,
          );
          outcome.skipped.addAll([
            for (final skip in generation.skipped)
              '${skip.widget} (no sample of ${skip.type})',
          ]);
          if (generation.added.isEmpty) continue;
          try {
            final checked = await writer.checked({
              generation.path: generation.content,
            }, 'Writing widget tests');
            if (task.isCancelled) break;
            await writer.write(checked);
            outcome.written.add(generation.path);
            outcome.widgets += generation.added.length;
          } on Object catch (error) {
            outcome.failed.add('$shown: ${ReadableError.describe(error)}');
          }
        }
        return outcome;
      },
    );
    if (!context.mounted) return;
    await _reportWritten(context, ref, outcome.written, outcome.summary);
  }

  /// Reloads the [written] files, reads the coverage again and tells
  /// [summary], or that nothing changed.
  static Future<void> _reportWritten(
    BuildContext context,
    WidgetRef ref,
    List<String> written,
    String summary,
  ) async {
    if (written.isNotEmpty) {
      await ref.read(openDocumentsProvider.notifier).reloadWritten(written);
    }
    ref.invalidate(coverageProvider);
    if (!context.mounted) return;
    if (written.isEmpty) {
      MessageBox.showInfo(context, 'Nothing was changed. $summary'.trim());
    } else {
      MessageBox.showSuccess(context, summary);
    }
  }
}
