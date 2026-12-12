import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/section_title.dart';
import 'package:material_ui/material_ui.dart';

/// A group headed by a plain [SectionTitle], never a box of its own: its
/// [title], with its [count] and [action], then its [children] one under
/// the other, always the same gap under the title, so every such group
/// reads alike.
class TitledGroup extends StatelessWidget {
  /// Creates the group [title] of [children].
  const TitledGroup(
    this.title, {
    super.key,
    required this.children,
    this.count,
    this.action,
  });

  /// The button acting on the whole group, such as Select All; none when
  /// null.
  final Widget? action;

  /// What the group holds, one under the other, with no gap between them.
  final List<Widget> children;

  /// How many entries the group holds, after [title]; none when null.
  final int? count;

  /// What the group is about.
  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.tiny,
      children: [
        SectionTitle(title, count: count, action: action),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ],
    );
  }
}
