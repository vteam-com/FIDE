import 'package:fide/constants/constants.dart';
import 'package:material_ui/material_ui.dart';

/// A recent project's entry text: its [name], then its attributes under
/// it in the secondary style ([facts], such as `v1.2.0+3 · 2 days ago`),
/// so every entry's attributes line up under the names.
class RecentProjectLabel extends StatelessWidget {
  /// Creates the label of the project [name], [facts] under it when known.
  const RecentProjectLabel({super.key, required this.name, this.facts});

  /// The project's attributes on one line; nothing under the name when
  /// null.
  final String? facts;

  /// The project's folder name.
  final String name;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.body,
        ),
        if (facts != null)
          Text(
            facts!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyle.secondary(context),
          ),
      ],
    );
  }
}
