import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/coverage_area.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_outline.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/coverage_step.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/test_view.dart';
import 'package:fide/providers/coverage_outline_notifier.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/widget_services/coverage_actions.dart';
import 'package:fide/widget_services/coverage_card.dart';
import 'package:fide/widget_services/test_runs.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/section_list.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:fide/widgets/split_panes.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_depth.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The project's code coverage and where to raise it, in the Test tab's
/// Coverage view: the [CoverageCard], the quick wins, each a kind of gap
/// code closes at once, then what is left to cover ([CoverageOutline]) in
/// a pane of its own filling the height left: the folders, those with the
/// most lines never run first, each opening its files, each opening the
/// declarations whose lines never ran, a click away from their code and
/// from Write Test.
///
/// It keeps the user's place: what a test just written covers shows at
/// once where it is, the rows staying in order, and the rows open and the
/// scroll position outlive the panel.
class CoverageView extends ConsumerWidget {
  /// Creates the view.
  const CoverageView({super.key});

  /// Names the split between the summary and what is left to cover.
  static const String _splitId = 'coverage';

  /// Names the pane of the card and the quick wins.
  static const String _summaryPaneId = 'summary';

  /// Keeps the place what is left to cover is scrolled to.
  static const PageStorageKey<String> _scrollKey = PageStorageKey('coverage');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ProjectAnalysisView<CoverageReport?>(
      analysis: ref.watch(coverageProvider),
      loadingMessage: TestStrings.readingTheCoverageReport,
      // The tab's ring shows it meanwhile
      isRinged: true,
      builder: (report) => report == null
          ? const SizedBox.shrink()
          : _content(context, ref, report),
    );
  }

  /// The card and the quick wins of [report], above what is left to cover;
  /// the card alone before a run measured any.
  Widget _content(BuildContext context, WidgetRef ref, CoverageReport report) {
    final steps = [
      for (final step in report.steps)
        if (step.kind.closesAtOnce) step,
    ];
    final isBusy = ref.watch(TestRuns.busyProvider);
    final summary = PanelScrollView(
      children: [
        CoverageCard(
          report,
          onMeasureChanged: isBusy
              ? null
              : () => TestRuns.runAffected(context, ref, report.rootPath),
        ),
        if (steps.isNotEmpty) _QuickWins(report, steps),
      ],
    );
    final outline = ref.watch(coverageOutlineProvider);
    if (!report.hasReport || outline == null) return summary;
    return SplitPanes(
      id: _splitId,
      panes: [
        SplitPane(_summaryPaneId, summary),
        SplitPane.section(
          TestStrings.leftToCover,
          SectionPanel(
            title: TestStrings.leftToCover,
            icon: TestView.coverage.icon,
            isScrollable: true,
            count: report.gaps.length,
            child: PanelScrollView.builder(
              key: _scrollKey,
              // As tall as its rows when few, up to the pane's height
              inDialog: true,
              sections: [_rows(ref, report, outline)],
            ),
          ),
        ),
      ],
    );
  }

  /// The rows of [outline]: its areas, then the files changed since
  /// [report] measured them and those no test run loaded.
  static List<WidgetBuilder> _rows(
    WidgetRef ref,
    CoverageReport report,
    CoverageOutline outline,
  ) {
    final open = ref.watch(coverageOpenProvider);
    final stale = [
      for (final file in report.stale)
        if (!outline.holds(file.path)) file,
    ];
    return [
      for (final area in outline.areas) ...[
        (_ /*context*/) => _AreaRow(area),
        if (open.contains(area.folder))
          for (final row in area.files)
            (_ /*context*/) =>
                TreeDepth(depth: 1, child: _FileBranch(report, row)),
      ],
      if (stale.isNotEmpty)
        (_ /*context*/) =>
            _FileList(TestStrings.changedSinceMeasured, report, stale),
      if (report.notMeasured case final files when files.isNotEmpty)
        (_ /*context*/) =>
            _FileList(TestStrings.notLoadedByAnyTest, report, files),
    ];
  }
}

/// A row of the Coverage view opening and closing what it holds, open
/// while [coverageOpenProvider] holds its [id].
class _Branch extends ConsumerWidget {
  const _Branch(
    this.id, {
    required this.name,
    required this.children,
    this.count,
    this.trailing = const [],
    this.actions = const [],
    this.isCode = false,
  });

  /// Buttons acting on what the row holds.
  final List<Widget> actions;

  /// Builds what the row holds, once open.
  final List<Widget> Function() children;

  /// How many entries the row holds; none told when null.
  final int? count;

  /// Names the row among those open.
  final String id;

  /// Whether [name] is code or a path.
  final bool isCode;

  /// The row's name.
  final String name;

  /// Facts at the row's end.
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TreeBranch.toggled(
    name: name,
    count: count,
    isCode: isCode,
    isExpanded: ref.watch(
      coverageOpenProvider.select((open) => open.contains(id)),
    ),
    onToggle: () => ref
        .read(coverageOpenProvider.notifier)
        .update(
          (open) => open.contains(id) ? open.difference({id}) : {...open, id},
        ),
    trailing: trailing,
    actions: actions,
    children: children,
  );
}

/// How many lines are left to cover, dimmed, in a row of the Coverage
/// view.
class _LinesLeft extends StatelessWidget {
  const _LinesLeft(this.lines);

  /// The lines left.
  final int lines;

  @override
  Widget build(BuildContext context) => Text(
    TestStrings.linesLeft(lines.count(AppStrings.lineNoun)),
    style: AppTextStyle.secondary(context),
  );
}

/// The gaps code closes at once, a step for each kind: Remove Dead Code,
/// Ignore in Coverage and Write Widget Tests, each with the coverage it
/// leads to, opening its gaps.
class _QuickWins extends ConsumerWidget {
  const _QuickWins(this.report, this.steps);

  /// The coverage the steps raise.
  final CoverageReport report;

  /// The steps, the cheapest first.
  final List<CoverageStep> steps;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionPanel(
    title: TestStrings.quickWins,
    icon: AppIcon.fix,
    isExpanded: true,
    count: steps.length,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.tiny,
      children: [
        Text(TestStrings.quickWinsHelp, style: AppTextStyle.secondary(context)),
        SectionList([
          for (final step in steps)
            _Branch(
              'step:${step.kind.name}',
              name: step.kind.title,
              trailing: [
                Text(
                  '${step.lines.count(AppStrings.lineNoun)} → '
                  '${step.percentAfter.percent}',
                  style: AppTextStyle.secondary(context),
                ),
              ],
              actions: [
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
                for (final gap in step.gaps) _GapRow(report, gap),
              ],
            ),
        ]),
      ],
    ),
  );
}

/// The row of a folder left to cover: the lines left in it, and its
/// share of lines run.
class _AreaRow extends StatelessWidget {
  const _AreaRow(this.area);

  /// The folder.
  final CoverageArea area;

  @override
  Widget build(BuildContext context) => _Branch(
    area.folder,
    name: area.folder,
    isCode: true,
    trailing: [
      if (area.linesLeft > 0) _LinesLeft(area.linesLeft),
      BadgeStatus.score(area.percent),
    ],
    // The files are rows of the lazy list
    children: () => const [],
  );
}

/// The row of a file left to cover, or completed since, opening its gaps
/// and those closed since; one changed since it was measured says so in
/// its place.
class _FileBranch extends StatelessWidget {
  const _FileBranch(this.report, this.row);

  /// The coverage the file is measured in.
  final CoverageReport report;

  /// The file and the gaps closed since.
  final CoverageOutlineFile row;

  @override
  Widget build(BuildContext context) {
    final (:file, :closed) = row;
    final isMeasured = file.state == CoverageState.measured;
    final left = file.uncoveredLines.length;
    return _Branch(
      file.path,
      name: p.basename(file.path),
      isCode: true,
      trailing: [
        if (isMeasured) ...[
          if (left > 0) _LinesLeft(left),
          BadgeStatus.score(file.percent),
        ] else
          BadgeStatus.warning(text: TestStrings.changed),
      ],
      children: () => [
        // In the order of the file, so closing a gap moves none
        for (final gap in [
          ...file.gaps,
          ...closed,
        ]..sort((a, b) => a.location.line.compareTo(b.location.line)))
          closed.contains(gap) ? _ClosedGapRow(gap) : _GapRow(report, gap),
      ],
    );
  }
}

/// The row of a declaration whose lines never ran, opening its code at
/// the first of them, with Write Test when the AI is what closes it.
class _GapRow extends ConsumerWidget {
  const _GapRow(this.report, this.gap);

  /// The declaration.
  final CoverageGap gap;

  /// The coverage telling it.
  final CoverageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TreeRow(
    icon: Icon(TestView.coverage.icon, size: AppIconSize.medium),
    name: gap.name,
    path: gap.location.path,
    rootPath: report.rootPath,
    note: TestStrings.neverRunLinesRanges(gap.ranges),
    trailing: [_LinesLeft(gap.lines.length)],
    actions: [
      if (!gap.kind.closesAtOnce)
        CompactIconButton(
          icon: gap.kind.actionIcon,
          tooltip: gap.kind.actionLabel,
          onPressed: () =>
              CoverageActions.close(context, ref, report, gap.kind, [gap]),
        ),
    ],
    onTap: () => openFileAtLine(ref.read, gap.location.path, gap.lines.first),
  );
}

/// The row of a declaration the tests written since cover, where its gap
/// was.
class _ClosedGapRow extends ConsumerWidget {
  const _ClosedGapRow(this.gap);

  /// The gap closed.
  final CoverageGap gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TreeRow(
    icon: StatusIndicator.tone(StatusTone.success),
    name: gap.name,
    detail: TestStrings.covered,
    onTap: () => openFileAtLine(ref.read, gap.location.path, gap.location.line),
  );
}

/// A row listing the files of the report in one state, each opening its
/// file.
class _FileList extends ConsumerWidget {
  const _FileList(this.name, this.report, this.files);

  /// The files, in order.
  final List<FileCoverage> files;

  /// What their state is.
  final String name;

  /// The coverage telling their state.
  final CoverageReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Branch(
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
}
