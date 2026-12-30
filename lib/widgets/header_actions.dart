import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// Buttons offered together in a header, such as a section's Stage All
/// and Discard All, or at the end of a `TreeRow`, on one line, as far
/// apart as they are everywhere; `ButtonWrap` is their counterpart in a
/// panel's body.
class HeaderActions extends StatelessWidget {
  /// Creates the header's buttons [children].
  const HeaderActions({super.key, required this.children});

  /// The buttons, in order.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: AppSpacing.tiny,
    children: children,
  );
}
