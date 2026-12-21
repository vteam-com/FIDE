import 'package:fide/constants/constants.dart';
import 'package:fide/models/overview_fact.dart';
import 'package:material_ui/material_ui.dart';

/// The code's plain facts on the project overview, read at a glance: each
/// a figure over what it counts, side by side, wrapping when narrow.
class OverviewFacts extends StatelessWidget {
  /// Creates the stats of [facts].
  const OverviewFacts(this.facts, {super.key});

  /// The facts shown, in order.
  final List<OverviewFact> facts;

  @override
  Widget build(BuildContext context) {
    final labelStyle = AppTextStyle.secondary(context);
    return Wrap(
      spacing: AppSpacing.huge,
      runSpacing: AppSpacing.large,
      children: [
        for (final fact in facts)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(fact.value, style: AppTextStyle.headline),
              Text(fact.label, style: labelStyle),
            ],
          ),
      ],
    );
  }
}
