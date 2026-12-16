import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// A project's version (`v1.2.0+3`) after its name, dimmed, alike in the
/// title bar and its recent projects menu, so windows open on copies of
/// one project tell apart.
class ProjectVersionLabel extends StatelessWidget {
  /// Creates the label showing [label].
  const ProjectVersionLabel(this.label, {super.key});

  /// The version as shown, from `Pubspec.versionLabel`.
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyle.body.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}
