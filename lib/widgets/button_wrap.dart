import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// Buttons offered together, such as an issue's fixes or a platform's
/// tasks, on as many lines as their width takes, each line apart from
/// the next as the buttons are from each other, so they read alike in
/// every panel.
class ButtonWrap extends StatelessWidget {
  /// Creates the buttons [children], placed along each line by
  /// [alignment].
  const ButtonWrap({
    super.key,
    required this.children,
    this.alignment = WrapAlignment.start,
  });

  /// How the buttons are placed along each line, such as a toolbar's
  /// groups at its two ends.
  final WrapAlignment alignment;

  /// The buttons, in order.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: alignment,
    spacing: AppSpacing.medium,
    runSpacing: AppSpacing.medium,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: children,
  );
}
