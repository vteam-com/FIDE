import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/container_counter.dart';
import 'package:material_ui/material_ui.dart';

/// The heading of a section of a panel, card or form step, its [count]
/// after it, with the [action] that applies to the whole section at its
/// end, if any.
class SectionTitle extends StatelessWidget {
  /// Creates the heading [text].
  const SectionTitle(this.text, {super.key, this.count, this.action});

  /// The button acting on the whole section, such as Fix All; none when
  /// null.
  final Widget? action;

  /// How many entries the section holds, as a counter after [text]; none
  /// when null.
  final int? count;

  /// Every section heading's style, also the title of a `SectionPanel`:
  /// as large as the panels' rows, set apart by its weight.
  static const TextStyle style = AppTextStyle.bodyStrong;

  /// The heading.
  final String text;

  @override
  Widget build(BuildContext context) {
    final heading = Text(text, style: style);
    final count = this.count;
    final action = this.action;
    if (count == null && action == null) return heading;
    final titled = Row(
      spacing: AppSpacing.medium,
      children: [
        Flexible(child: heading),
        if (count != null) ContainerCounter(count: count),
      ],
    );
    if (action == null) return titled;
    // The heading takes all the room left, so the action sits at the end
    return Row(
      spacing: AppSpacing.medium,
      children: [
        Expanded(child: titled),
        action,
      ],
    );
  }
}
