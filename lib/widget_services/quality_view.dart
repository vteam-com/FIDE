import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/output_fix.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/widget_services/issue_row.dart';
import 'package:fide/widget_services/output_panel.dart';
import 'package:fide/widget_services/project_quality_card.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The project's quality, in the Test tab's Quality view, the one place
/// verifying it: the [ProjectQualityCard], its issues the same rows as
/// the overview's, then what `dart analyze` printed, links opening each
/// place it names, until cleared, badged with its diagnostics' count and
/// fixed as the overview fixes them: Fix opens the How to Fix of its most
/// serious issue, the same Dart analyzer row of the overview's Worth a
/// look. A loading message alone while fCheck first analyzes it, as the
/// Test tab's ring shows that work.
class QualityView extends ConsumerWidget {
  /// Creates the view.
  const QualityView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quality = ref.watch(projectQualityProvider);
    if (quality == null) {
      return const EmptyState(
        message: QualityStrings.analyzingTheProjectSQuality,
      );
    }
    return PanelScrollView(
      children: [
        ProjectQualityCard(quality),
        if (ref.watch(dartAnalysisProvider).value case final analysis?
            when !identical(analysis, ref.watch(clearedDartAnalysisProvider)))
          OutputPanel(
            title: QualityStrings.dartAnalyze,
            count: analysis.diagnostics.isEmpty
                ? null
                : analysis.diagnostics.length,
            text: analysis.output,
            fix: switch (analysis.issues) {
              [final worst, ...] => OutputFix(
                AppStrings.fix,
                () => IssueRow.showDetails(context, worst),
                usesAi: false,
              ),
              [] => null,
            },
            onClear: () =>
                ref.read(clearedDartAnalysisProvider.notifier).set(analysis),
          ),
      ],
    );
  }
}
