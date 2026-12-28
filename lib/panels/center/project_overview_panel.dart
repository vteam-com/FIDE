import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/attention_kind.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/overview_progress_provider.dart';
import 'package:fide/providers/project_verdict_provider.dart';
import 'package:fide/widget_services/center_view_close_button.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widget_services/overview_measure_row.dart';
import 'package:fide/widget_services/project_header.dart';
import 'package:fide/widget_services/project_verdict_card.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/no_project_placeholder.dart';
import 'package:fide/widgets/page_scroll_view.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/titled_group.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown in the center panel when no file is open, or over open files as
/// [CenterView.overview]: the current project's [ProjectHeader] over its
/// [ProjectVerdict], answering "what should I do next?": its hero
/// ([ProjectVerdictCard]) with the checks' progress and the code at a glance, the issues and
/// measures worth a look by [AttentionKind], the most pressing first, each opening its fix
/// or its review at its chevron, then every other check in its
/// place, all good or still to come, none told twice.
class ProjectOverviewPanel extends ConsumerWidget {
  /// Creates the overview of the current project.
  const ProjectOverviewPanel({super.key});

  /// Whether the overview draws straight on the workspace gradient, its
  /// cards floating there: all but its analysis failure, whose error
  /// color reads at WCAG AA only on the panel surface.
  static bool isClear(WidgetRef ref) => !ref.watch(
    projectOverviewProvider.select((analysis) => analysis.hasError),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A project loading shows centered, as in the side panels
    if (ref.watch(projectLoadingProvider)) return const NoProjectPlaceholder();
    final analysis = ref.watch(projectOverviewProvider);
    // The project's identity and every check in its place show while the
    // first analysis runs
    final isFirstAnalysis = analysis.value == null && !analysis.hasError;
    final hasProject = ref.watch(currentProjectPathProvider) != null;
    if (isFirstAnalysis && hasProject) {
      return _overview(ref);
    }
    return ProjectAnalysisView(
      analysis: analysis,
      builder: (overview) =>
          overview == null ? const NoProjectPlaceholder() : _overview(ref),
    );
  }

  /// The project's identity, with a close button over open files.
  Widget _header(WidgetRef ref) {
    return ProjectHeader(
      actions: [
        // Shown over open files: closing returns to them
        if (ref.watch(centerViewProvider) == CenterView.overview)
          const CenterViewCloseButton(),
      ],
    );
  }

  /// The header, the hero, what is worth a look so far, then every other
  /// check in its place, whether its result is in or still to come.
  Widget _overview(WidgetRef ref) {
    final verdict = ref.watch(projectVerdictProvider);
    return PageScrollView(
      children: [
        _header(ref),
        _Hero(verdict),
        if (verdict.toLookCount > 0) _WorthALook(verdict),
        _Checks(verdict),
      ],
    );
  }
}

/// What is worth a look, by [AttentionKind], the most pressing first.
class _WorthALook extends StatelessWidget {
  const _WorthALook(this.verdict);

  /// The verdict shown.
  final ProjectVerdict verdict;

  @override
  Widget build(BuildContext context) => SectionPanel(
    title: QualityStrings.worthALook,
    count: verdict.toLookCount,
    isExpanded: true,
    rightWidget: CopyButton.findings(text: () => verdict.toLookText),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.large,
      children: [
        for (final kind in AttentionKind.values)
          if (verdict.countOf(kind) case final count when count > 0)
            TitledGroup(
              kind.label,
              count: count,
              children: [
                ...IssueRow.all(verdict.issuesOf(kind)),
                if (kind == AttentionKind.action)
                  for (final measure in verdict.toLook)
                    OverviewMeasureRow(measure),
              ],
            ),
      ],
    ),
  );
}

/// Every check not worth a look, a row each in a fixed order: all good,
/// or still to come, holding its place.
class _Checks extends ConsumerWidget {
  const _Checks(this.verdict);

  /// The verdict shown.
  final ProjectVerdict verdict;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final measures = verdict.settledIn(ref.watch(overviewProgressProvider));
    if (measures.isEmpty) return const SizedBox.shrink();
    final good = measures.where((measure) => measure.isGood).length;
    return SectionPanel(
      title: good == measures.length
          ? AppStrings.allGood
          : QualityStrings.checksHeading,
      count: measures.length,
      isExpanded: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final measure in measures)
            OverviewMeasureRow(measure, key: ValueKey(measure.kind)),
        ],
      ),
    );
  }
}

/// The overview's hero, a widget of its own, so a check starting or ending
/// rebuilds it alone, not the page's lists.
class _Hero extends ConsumerWidget {
  const _Hero(this.verdict);

  /// The verdict shown.
  final ProjectVerdict verdict;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ProjectVerdictCard(
    verdict,
    progress: ref.watch(overviewProgressProvider),
  );
}
