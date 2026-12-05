import 'package:fide/constants/constants.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/coverage_step.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/providers/coverage_providers.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/widget_services/coverage_actions.dart';
import 'package:fide/widget_services/coverage_card.dart';
import 'package:fide/widget_services/file_location_row.dart';
import 'package:fide/widget_services/quick_fix_prompts.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/expansion_chevron.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// The project's code coverage and the path to complete it, in the Test
/// tab's Coverage view: the
/// [CoverageCard], then each step closing a kind of gap, the cheapest
/// first, with the coverage it leads to and the action taking it, then the
/// files left to cover, each listing the declarations whose lines never
/// ran, a click away.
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
  final Set<String> _expanded = {};

  @override
  Widget build(BuildContext context) {
    return ProjectAnalysisView<CoverageReport?>(
      analysis: ref.watch(coverageProvider),
      loadingMessage: 'Reading the coverage report…',
      // The tab's ring shows it meanwhile
      isRinged: true,
      builder: (report) => report == null
          ? const SizedBox.shrink()
          : PanelScrollView(
              children: [
                CoverageCard(report),
                if (report.hasReport) ...[
                  if (report.steps case final steps when steps.isNotEmpty)
                    _path(report, steps),
                  _files(report),
                ],
              ],
            ),
    );
  }

  /// The steps to complete coverage, each opening its gaps.
  Widget _path(CoverageReport report, List<CoverageStep> steps) {
    return SectionPanel(
      title: 'Path to 100%',
      icon: Icons.flag_outlined,
      isExpanded: true,
      count: steps.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.tiny,
        children: [
          Text(
            'Each step closes a kind of gap, the cheapest first, leading to '
            'the coverage beside it. Tap a step to list its gaps.',
            style: AppTextStyle.secondary(context),
          ),
          _list([
            for (final step in steps)
              _branch(
                'step:${step.kind.name}',
                name: step.kind.title,
                trailing: Text(
                  '${step.lines.count('line')} → ${step.percentAfter}%',
                  style: AppTextStyle.secondary(context),
                ),
                actions: [
                  if (_actionOf(report, step) case final action?)
                    CompactTextButton(
                      label: step.kind.actionLabel,
                      onPressed: action,
                    ),
                ],
                children: [for (final gap in step.gaps) _gapRow(report, gap)],
              ),
          ]),
        ],
      ),
    );
  }

  /// The files left to cover, the most covered first, then those
  /// changed since the report and those no test run loaded.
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
      title: 'Files',
      icon: Icons.description_outlined,
      isExpanded: true,
      count: incomplete.length + stale.length + notMeasured.length,
      child: _list([
        for (final file in incomplete)
          _branch(
            file.path,
            name: p.relative(file.path, from: root),
            trailing: BadgeStatus.score(file.percent),
            children: [for (final gap in file.gaps) _gapRow(report, gap)],
          ),
        if (stale.isNotEmpty)
          _fileList(report, 'Changed since measured (${stale.length})', stale),
        if (notMeasured.isNotEmpty)
          _fileList(
            report,
            'Not loaded by any test run (${notMeasured.length})',
            notMeasured,
          ),
      ]),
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
    children: [
      for (final file in files)
        TreeRow.filePath(
          file.path,
          rootPath: report.rootPath,
          onTap: () => openFileAtLine(ref, file.path, 1),
        ),
    ],
  );

  /// A branch keyed [key] in [_expanded], named [name], with [trailing]
  /// and [actions] on its row, opening and closing [children].
  Widget _branch(
    String key, {
    required String name,
    required List<Widget> children,
    Widget? trailing,
    List<Widget> actions = const [],
  }) {
    final isExpanded = _expanded.contains(key);
    return TreeBranch(
      header: TreeRow(
        icon: ExpansionChevron(isExpanded: isExpanded),
        name: name,
        highlighted: isExpanded,
        trailing: [?trailing],
        actions: actions,
        onTap: () => setState(
          () => isExpanded ? _expanded.remove(key) : _expanded.add(key),
        ),
      ),
      isExpanded: isExpanded,
      children: children,
    );
  }

  /// The row of [gap], opening its declaration, with Write Test when the
  /// AI is what closes it.
  Widget _gapRow(CoverageReport report, CoverageGap gap) => FileLocationRow(
    name: gap.name,
    path: gap.path,
    line: gap.line,
    rootPath: report.rootPath,
    icon: Icons.track_changes,
    note: 'Never run: lines ${gap.ranges}',
    actions: [
      if (gap.kind == CoverageGapKind.untested)
        CompactIconButton(
          icon: AppIcon.ai,
          tooltip: CoverageGapKind.untested.actionLabel,
          onPressed: () => CoverageActions.writeTest(ref, report, gap),
        ),
    ],
  );

  /// What [step]'s button does; null for the step whose gaps each take
  /// their own Write Test.
  VoidCallback? _actionOf(CoverageReport report, CoverageStep step) =>
      switch (step.kind) {
        CoverageGapKind.unused => () => applyQuickFix(
          context,
          ref,
          QuickFix.removeDeadCode,
        ),
        CoverageGapKind.entryPoint => () => CoverageActions.ignore(
          context,
          ref,
          report,
          step.gaps,
        ),
        CoverageGapKind.untestedWidget =>
          () => CoverageActions.writeWidgetTests(
            context,
            ref,
            report,
            step.files,
          ),
        CoverageGapKind.untested => null,
      };

  /// [children] in a list scrolling within a section's height.
  static Widget _list(List<Widget> children) => ConstrainedBox(
    constraints: const BoxConstraints(maxHeight: AppSize.sectionListMaxHeight),
    child: ListView(shrinkWrap: true, children: children),
  );
}
