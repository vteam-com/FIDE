import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/project_verdict.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/project_verdict_provider.dart';
import 'package:fide/widget_services/center_view_close_button.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widget_services/overview_measure_row.dart';
import 'package:fide/widget_services/project_header.dart';
import 'package:fide/widget_services/project_verdict_card.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/no_project_placeholder.dart';
import 'package:fide/widgets/page_scroll_view.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown in the center panel when no file is open, or over open files as
/// [CenterView.overview]: the current project's [ProjectHeader] over its
/// [ProjectVerdict], answering "what should I do next?": the quality score
/// with the other scores as gauges, the issues and measures worth a look,
/// the most pressing first, each opening its fix or its review, the
/// measures all good, then the code's plain facts.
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
    // The project's identity, read from its pubspec and icon, shows while
    // the first analysis runs
    final isFirstAnalysis = analysis.value == null && !analysis.hasError;
    final hasProject = ref.watch(currentProjectPathProvider) != null;
    if (isFirstAnalysis && hasProject) {
      return _analyzing(ref);
    }
    return ProjectAnalysisView(
      analysis: analysis,
      builder: (overview) =>
          overview == null ? const NoProjectPlaceholder() : _overview(ref),
    );
  }

  /// The project's header over a busy bar, while its first analysis runs.
  Widget _analyzing(WidgetRef ref) {
    return PageScrollView(children: [_header(ref), const LoadingPlaceholder()]);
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

  /// The header, the verdict on the project, what is worth a look, what
  /// is all good and the code's plain facts.
  Widget _overview(WidgetRef ref) {
    final verdict = ref.watch(projectVerdictProvider);
    return PageScrollView(
      children: [
        _header(ref),
        if (verdict == null)
          const LoadingPlaceholder()
        else ...[
          ProjectVerdictCard(verdict),
          if (verdict.toLookCount > 0)
            _section(AppStrings.worthALook, [
              ...IssueRow.all(verdict.issues),
              for (final measure in verdict.toLook) OverviewMeasureRow(measure),
            ], copied: verdict.toLookText),
          if (verdict.allGood case final allGood when allGood.isNotEmpty)
            _section(AppStrings.allGood, [
              for (final measure in allGood) OverviewMeasureRow(measure),
            ]),
          SectionPanel(
            title: AppStrings.atAGlance,
            isExpanded: true,
            rightWidget: CopyButton(
              text: () => verdict.facts.join(AppStrings.factSeparator),
            ),
            child: Builder(
              builder: (context) => Text(
                verdict.facts.join(AppStrings.factSeparator),
                style: AppTextStyle.secondary(context),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// A section of the overview titled [title], listing [rows] with their
  /// count, and a button copying [copied] when given.
  static Widget _section(String title, List<Widget> rows, {String? copied}) =>
      SectionPanel(
        title: title,
        count: rows.length,
        isExpanded: true,
        rightWidget: copied == null ? null : CopyButton(text: () => copied),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        ),
      );
}
