import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// A [label], then its [facts] dimmed, each after
/// [AppStrings.factSeparator], on one line cut short at its end: a diff
/// side's name and sizes, a layer's name and file count; or the facts
/// alone ([FactsLabel.only]), such as a commit's age and hash.
class FactsLabel extends StatelessWidget {
  /// Creates the line naming [label] and telling its [facts].
  const FactsLabel(
    String this.label, {
    super.key,
    required this.facts,
    this.style = AppTextStyle.captionStrong,
  });

  /// Creates the line telling [facts] alone, dimmed, about what the row
  /// around it names.
  const FactsLabel.only(this.facts, {super.key})
    : label = null,
      style = AppTextStyle.caption;

  /// The facts, in order.
  final List<String> facts;

  /// What the facts tell about; none for [FactsLabel.only].
  final String? label;

  /// The style of [label].
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final label = this.label;
    final dimmed = AppTextStyle.secondary(context);
    final told = facts.join(AppStrings.factSeparator);
    return Text.rich(
      label == null
          ? TextSpan(text: told, style: dimmed)
          : TextSpan(
              text: label,
              children: [
                if (facts.isNotEmpty)
                  TextSpan(
                    text: '${AppStrings.factSeparator}$told',
                    style: dimmed,
                  ),
              ],
            ),
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
