import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/clock_time.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/set_toggle.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/test_failure.dart';
import 'package:fide/models/test_results.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/ai_request.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/test_results_notifier.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widget_services/test_runs.dart';
import 'package:fide/widgets/busy_bar.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/figure_stat.dart';
import 'package:fide/widgets/section_list.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_indent.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// How the last test run went, or the one going on, over its output in the
/// Test tab's Tests view: how many tests passed, failed and were skipped
/// and how far the run is, then its failures, each telling why, a click
/// away from its test and from Fix with AI, then its test files. Nothing
/// before a run.
class TestResultsView extends ConsumerWidget {
  /// Creates the view of the results of the project at [projectPath].
  const TestResultsView(this.projectPath, {super.key});

  /// Folder of the project tested.
  final String projectPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(testResultsProvider);
    if (results == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sectionGap,
      children: [
        _ResultsSummary(results),
        if (results.failures.isNotEmpty)
          _Failures(projectPath, results.failures),
        if (results.files.isNotEmpty) _TestFiles(projectPath, results),
      ],
    );
  }
}

/// The figures of [results], over how far the run is.
class _ResultsSummary extends StatelessWidget {
  const _ResultsSummary(this.results);

  /// The results told.
  final TestResults results;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tone = results.failed > 0 ? StatusTone.error : StatusTone.success;
    final style = AppTextStyle.secondary(context);
    return SectionPanel(
      title: TestStrings.results,
      icon: TestView.tests.icon,
      isExpanded: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.medium,
        children: [
          Wrap(
            spacing: AppSpacing.huge,
            runSpacing: AppSpacing.medium,
            children: [
              FigureStat(
                results.passed.localized,
                TestStrings.passed,
                color: results.passed > 0
                    ? StatusTone.success.readableIn(colors)
                    : null,
              ),
              FigureStat(
                results.failed.localized,
                AppStrings.failedStatus,
                color: results.failed > 0
                    ? StatusTone.error.readableIn(colors)
                    : null,
              ),
              FigureStat(results.skipped.localized, TestStrings.skipped),
            ],
          ),
          if (results.fileCount > 0) ...[
            BusyBar.progress(results.progress, color: tone.readableIn(colors)),
            Text(
              TestStrings.filesDoneOf(
                results.filesDone.localized,
                results.fileCount.count(TestStrings.testFileNoun),
              ),
              style: style,
            ),
          ],
          if (results.isRunning)
            Text(
              _step,
              style: style,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }

  /// What the run is at: the test running, or what comes before the first
  /// and after the last.
  String get _step => switch (results) {
    TestResults(:final running?) => running,
    TestResults(:final filesDone, :final fileCount)
        when fileCount > 0 && filesDone >= fileCount =>
      TestStrings.finishingTheRun,
    _ => TestStrings.buildingTheTests,
  };
}

/// The tests that failed, each opening on why, with Run Failed Tests.
class _Failures extends ConsumerStatefulWidget {
  const _Failures(this.projectPath, this.failures);

  /// The failures, in the order they came.
  final List<TestFailure> failures;

  /// Folder of the project tested.
  final String projectPath;

  @override
  ConsumerState<_Failures> createState() => _FailuresState();
}

/// The state of [_Failures]: those closed, as each opens on why it failed.
class _FailuresState extends ConsumerState<_Failures> {
  /// The failures closed, by place and name.
  final Set<String> _closed = {};

  @override
  Widget build(BuildContext context) {
    final isBusy = ref.watch(TestRuns.busyProvider);
    return SectionPanel(
      title: TestStrings.failures,
      icon: StatusTone.error.icon,
      isExpanded: true,
      count: widget.failures.length,
      rightWidget: CompactTextButton(
        icon: AppIcon.play,
        label: TestStrings.runFailedTests,
        onPressed: isBusy
            ? null
            : () => TestRuns.runFailed(context, ref, widget.projectPath),
      ),
      child: SectionList.builder(
        itemCount: widget.failures.length,
        itemBuilder: (_ /*context*/, index) => _row(widget.failures[index]),
      ),
    );
  }

  /// The row of [failure], holding why it failed and its place.
  Widget _row(TestFailure failure) {
    final TestFailure(:name, :location, :reason, :details) = failure;
    final key = '$location $name';
    return TreeBranch.toggled(
      name: name,
      isCode: false,
      isExpanded: !_closed.contains(key),
      onToggle: () => setState(() => _closed.toggle(key)),
      actions: [
        CompactIconButton(
          icon: AppIcon.ai,
          tooltip: RunStrings.fixErrors,
          onPressed: () => ref
              .read(aiRequestsProvider)
              .fixErrors(
                '$name (${location.shownIn(widget.projectPath)})\n$details',
                TestStrings.aiErrorsOfTests,
              ),
        ),
      ],
      children: () => [
        TreeIndent(child: Text(reason, style: AppTextStyle.code)),
        FileLocationRow(
          path: location.path,
          line: location.line,
          rootPath: widget.projectPath,
        ),
      ],
    );
  }
}

/// The test files of a run, each with how it went, its tests and the time
/// they took, opening the file.
class _TestFiles extends ConsumerWidget {
  const _TestFiles(this.projectPath, this.results);

  /// Folder of the project tested.
  final String projectPath;

  /// The results holding the files.
  final TestResults results;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = results.files;
    return SectionPanel(
      title: TestStrings.testFiles,
      icon: Icons.description_outlined,
      count: files.length,
      builder: (_ /*context*/) => SectionList.builder(
        itemCount: files.length,
        itemBuilder: (context, index) {
          final file = files[index];
          return TreeRow(
            icon: StatusIndicator.tone(file.tone),
            name: file.path,
            path: file.path,
            rootPath: projectPath,
            showPath: true,
            trailing: [
              Text(
                [
                  file.tests.count(AppStrings.testNoun),
                  if (file.took >= AppDuration.elapsedTick)
                    file.took.elapsedLabel,
                ].join(AppStrings.factSeparator),
                style: AppTextStyle.secondary(context),
              ),
            ],
            onTap: () => openFile(ref.read, file.path),
          );
        },
      ),
    );
  }
}
