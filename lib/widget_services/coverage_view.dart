import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/coverage_step.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/set_toggle.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/widget_services/coverage_actions.dart';
import 'package:fide/widget_services/coverage_card.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/section_list.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:fide/widgets/split_panes.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The project's code coverage and the path to complete it, in the Test
/// tab's Coverage view: the
/// [CoverageCard], then each step closing a kind of gap, the cheapest
/// first, with the coverage it leads to and the action taking it, then the
/// files left to cover, each listing the declarations whose lines never
/// ran, a click away, in a pane of their own filling the height left.
///
/// The steps: Remove Dead Code, Ignore in Coverage for entry points and
/// Write Widget Tests for the widgets no test pumps are code alone; Write
/// Test, on each declaration no test runs, asks the AI, as only it can
/// tell what a test should check.
class CoverageView extends ConsumerStatefulWidget {
  /// Creates the view.
  const CoverageView({super.key});

  @override
  ConsumerState<CoverageView> createState() => _CoverageViewState();
}

/// The Coverage view's state: the steps and files whose gaps are shown.
class _CoverageViewState extends ConsumerState<CoverageView> {
  /// Names the split between the summary and the files.
  static const String _splitId = 'coverage';

  /// Names the pane of the card and the steps, above the files.
  static const String _summaryPaneId = 'summary';

  final Set<String> _expanded = {};

  @override
  Widget build(BuildContext context) {
    return ProjectAnalysisView<CoverageReport?>(
      analysis: ref.watch(coverageProvider),
      loadingMessage: TestStrings.readingTheCoverageReport,
      // The tab's ring shows it meanwhile
      isRinged: true,
      builder: (report) =>
          report == null ? const SizedBox.shrink() : _content(report),
    );
  }

  /// The card and the steps of [report], above the files left to cover;
  /// the card alone before a run measured any.
  Widget _content(CoverageReport report) {
    final steps = report.steps;
    final summary = PanelScrollView(
      children: [
        CoverageCard(report),
        if (report.hasReport && steps.isNotEmpty) _path(report, steps),
      ],
    );
    if (!report.hasReport) return summary;
    return SplitPanes(
      id: _splitId,
      panes: [
        SplitPane(_summaryPaneId, summary),
        SplitPane.section(TestStrings.files, _files(report)),
      ],
    );
  }

  /// The steps to complete coverage, each opening its gaps.
  Widget _path(CoverageReport report, List<CoverageStep> steps) {
    return SectionPanel(
      title: TestStrings.pathToFullCoverage,
      icon: Icons.flag_outlined,
      isExpanded: true,
      count: steps.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.tiny,
        children: [
          Text(
            TestStrings.eachStepClosesAKind,
            style: AppTextStyle.secondary(context),
          ),
          SectionList([
            for (final step in steps)
              _branch(
                'step:${step.kind.name}',
                name: step.kind.title,
                trailing: Text(
                  '${step.lines.count(AppStrings.lineNoun)} → ${step.percentAfter.percent}',
                  style: AppTextStyle.secondary(context),
                ),
                actions: [
                  if (step.kind.closesAtOnce)
                    CompactTextButton(
                      icon: step.kind.actionIcon,
                      label: step.kind.actionLabel,
                      onPressed: () => CoverageActions.close(
                        context,
                        ref,
                        report,
                        step.kind,
                        step.gaps,
                      ),
                    ),
                ],
                children: () => [
                  for (final gap in step.gaps) _gapRow(report, gap),
                ],
              ),
          ]),
        ],
      ),
    );
  }

  /// The files left to cover, the most covered first, then those
  /// changed since the report and those no test run loaded; only the rows
  /// in view are built.
  Widget _files(CoverageReport report) {
    final root = report.rootPath;
    final incomplete =
        [
          for (final file in report.files)
            if (file.state == CoverageState.measured && !file.isComplete) file,
        ]..sort(
          (a, b) => switch (b.percent.compareTo(a.percent)) {
            0 => a.path.compareTo(b.path),
            final order => order,
          },
        );
    final stale = report.stale;
    final notMeasured = report.notMeasured;
    return SectionPanel(
      title: TestStrings.files,
      icon: Icons.description_outlined,
      isScrollable: true,
      count: incomplete.length + stale.length + notMeasured.length,
      child: PanelScrollView.builder(
        // As tall as its rows when they are few, up to the pane's height
        inDialog: true,
        sections: [
          [
            for (final file in incomplete)
              (_ /*context*/) => _branch(
                file.path,
                name: ProjectPaths(root).relativeOf(file.path),
                isCode: true,
                trailing: BadgeStatus.score(file.percent),
                children: () => [
                  for (final gap in file.gaps) _gapRow(report, gap),
                ],
              ),
            if (stale.isNotEmpty)
              (_ /*context*/) =>
                  _fileList(report, TestStrings.changedSinceMeasured, stale),
            if (notMeasured.isNotEmpty)
              (_ /*context*/) => _fileList(
                report,
                TestStrings.notLoadedByAnyTest,
                notMeasured,
              ),
          ],
        ],
      ),
    );
  }

  /// A branch named [name] listing [files], each opening its file.
  Widget _fileList(
    CoverageReport report,
    String name,
    List<FileCoverage> files,
  ) => _branch(
    name,
    name: name,
    count: files.length,
    children: () => [
      for (final file in files)
        TreeRow.filePath(
          file.path,
          rootPath: report.rootPath,
          onTap: () => openFile(ref.read, file.path),
        ),
    ],
  );

  /// A branch keyed [key] in [_expanded], named [name], in code style
  /// when [isCode], with [count], [trailing] and [actions] on its row,
  /// opening and closing [children], built when open.
  Widget _branch(
    String key, {
    required String name,
    required List<Widget> Function() children,
    int? count,
    Widget? trailing,
    List<Widget> actions = const [],
    bool isCode = false,
  }) => TreeBranch.toggled(
    name: name,
    count: count,
    isCode: isCode,
    isExpanded: _expanded.contains(key),
    onToggle: () => setState(() => _expanded.toggle(key)),
    trailing: [?trailing],
    actions: actions,
    children: children,
  );

  /// The row of [gap], opening its declaration, with Write Test when the
  /// AI is what closes it.
  Widget _gapRow(CoverageReport report, CoverageGap gap) => FileLocationRow(
    name: gap.name,
    path: gap.location.path,
    line: gap.location.line,
    rootPath: report.rootPath,
    icon: TestView.coverage.icon,
    note: TestStrings.neverRunLinesRanges(gap.ranges),
    actions: [
      if (!gap.kind.closesAtOnce)
        CompactIconButton(
          icon: gap.kind.actionIcon,
          tooltip: gap.kind.actionLabel,
          onPressed: () =>
              CoverageActions.close(context, ref, report, gap.kind, [gap]),
        ),
    ],
  );
}
