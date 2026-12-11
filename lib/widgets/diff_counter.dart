import 'package:fide/constants/constants.dart';
import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:material_ui/material_ui.dart';

/// Represents `DiffCounter`.
class DiffCounter extends StatelessWidget {
  const DiffCounter({super.key, required this.gitStats});

  final GitDiffStats? gitStats;

  @override
  Widget build(BuildContext context) {
    if (gitStats == null || !gitStats!.hasChanges) {
      return const SizedBox.shrink();
    }

    final parts = <Widget>[];

    if (gitStats!.added > 0) {
      parts.add(BadgeStatus.addition(count: gitStats!.added));
    }

    if (gitStats!.removed > 0) {
      parts.add(BadgeStatus.deletion(count: gitStats!.removed));
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.tiny,
      children: parts,
    );
  }
}
