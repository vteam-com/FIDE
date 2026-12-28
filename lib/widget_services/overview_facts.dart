import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/overview_fact.dart';
import 'package:fide/providers/overview_navigation.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/figure_stat.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The code's plain facts on the project overview, read at a glance: each
/// a figure over what it counts, side by side, wrapping when narrow; a
/// fact a view tells more about (the layers, the architecture graph)
/// ends its figure with the Review chevron opening it, as a row does.
class OverviewFacts extends ConsumerWidget {
  /// Creates the stats of [facts].
  const OverviewFacts(this.facts, {super.key});

  /// The facts shown, in order.
  final List<OverviewFact> facts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Wrap(
      spacing: AppSpacing.huge,
      runSpacing: AppSpacing.large,
      children: [
        for (final fact in facts)
          FigureStat(
            fact.value,
            fact.label,
            action: switch (fact.review) {
              final kind? => CompactIconButton(
                icon: AppIcon.review,
                tooltip: AppStrings.showView(kind.label),
                onPressed: () => reviewOverviewMeasure(ref.read, kind),
              ),
              null => null,
            },
          ),
      ],
    );
  }
}
