import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// A [label], then its [facts] dimmed, each after
/// [AppStrings.factSeparator], on one line cut short at its end: a diff
/// side's name and sizes, a layer's name and file count.
class FactsLabel extends StatelessWidget {
  /// Creates the line naming [label] and telling its [facts].
  const FactsLabel(
    this.label, {
    super.key,
    required this.facts,
    this.style = AppTextStyle.captionStrong,
  });

  /// The facts, in order.
  final List<String> facts;

  /// What the facts tell about.
  final String label;

  /// The style of [label].
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: label,
      children: [
        for (final fact in facts)
          TextSpan(
            text: '${AppStrings.factSeparator}$fact',
            style: AppTextStyle.secondary(context),
          ),
      ],
    ),
    style: style,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
  );
}
