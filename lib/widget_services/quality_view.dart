import 'package:fide/constants/app_strings.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/widget_services/output_panel.dart';
import 'package:fide/widget_services/project_quality_card.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The project's quality, in the Test tab's Quality view, the one place
/// verifying it: the [ProjectQualityCard], its issues the same rows as
/// the overview's, then what `dart analyze` printed, links opening each place it names,
/// until cleared. A loading message alone while fCheck first analyzes
/// it, as the Test tab's ring shows that work.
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
            text: analysis.output,
            onClear: () =>
                ref.read(clearedDartAnalysisProvider.notifier).set(analysis),
          ),
      ],
    );
  }
}
