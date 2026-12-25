import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// Dimmed text on one line, ellipsized, following what it qualifies: a
/// project's version (`v1.2.0+3`) after its name, alike in the title bar
/// and its recent projects menu, so windows open on copies of one project
/// tell apart, and what the debug toolbar targets (`DebugTarget`).
class DimmedLabel extends StatelessWidget {
  /// Creates the label showing [label].
  const DimmedLabel(this.label, {super.key});

  /// The text shown.
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyle.secondaryBody(context),
    );
  }
}
