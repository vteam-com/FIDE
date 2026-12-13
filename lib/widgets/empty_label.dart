import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// The line saying a section, pane, folder or list has nothing in it, such
/// as "No changes" or "empty folder": dimmed, centered across the container
/// it fills, at least a row tall; a whole panel with nothing to show uses
/// `EmptyState`. A missing value in a row is plain dimmed text, not this.
class EmptyLabel extends StatelessWidget {
  /// Creates the line reading [text].
  const EmptyLabel(this.text, {super.key});

  /// What is missing.
  final String text;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.rowHeight),
      child: Center(
        heightFactor: 1,
        child: Padding(
          padding: AppPadding.listItem,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: AppTextStyle.secondary(context),
          ),
        ),
      ),
    );
  }
}
