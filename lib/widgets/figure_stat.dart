import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// A figure over what it counts, read at a glance: the project overview's
/// tallies and the code's facts alike.
class FigureStat extends StatelessWidget {
  /// Creates the stat of [value], counting [label].
  const FigureStat(
    this.value,
    this.label, {
    super.key,
    this.color,
    this.action,
  });

  /// The button after the figure, opening what tells more; none when null.
  final Widget? action;

  /// The figure's color, readable on the surface; the text's when null.
  final Color? color;

  /// What [value] counts.
  final String label;

  /// The figure.
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: AppTextStyle.headline.copyWith(color: color)),
          ?action,
        ],
      ),
      Text(label, style: AppTextStyle.secondary(context)),
    ],
  );
}
