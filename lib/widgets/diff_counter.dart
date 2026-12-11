import 'package:fide/constants/constants.dart';
import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:material_ui/material_ui.dart';

/// The lines a change adds and removes, as a green and a red badge side
/// by side, each shown only when it counts some; nothing when there are
/// no changes.
class DiffCounter extends StatelessWidget {
  /// Creates the counter of [gitStats].
  const DiffCounter({super.key, required this.gitStats});

  /// The lines added and removed; null when unknown, showing nothing.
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
