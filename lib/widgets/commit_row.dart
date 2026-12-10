import 'package:fide/constants/constants.dart';
import 'package:fide/models/relative_time.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/services/git_service.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:material_ui/material_ui.dart';

/// One commit of the Recent Commits list: who made it as their initials
/// before its subject, then how long ago and its short hash; a commit
/// still waiting to be pushed is in the primary color, with an upload
/// glyph. The tooltip gives the author's full name, the exact date and
/// the full hash.
class CommitRow extends StatelessWidget {
  /// Creates the row of [commit].
  const CommitRow(this.commit, {super.key});

  /// What the tooltip says of a commit the upstream branch lacks.
  static const String _notPushed = 'Not pushed yet';

  /// The commit shown.
  final GitCommit commit;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final shortHash = commit.hash.substring(0, AppMetric.gitHashShortLength);
    return TreeRow(
      // Its width fixed, so every subject starts at the same place
      icon: SizedBox(
        width: AppSize.compactControl,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: BadgeStatus.tone(
            StatusTone.neutral,
            text: commit.authorInitials,
          ),
        ),
      ),
      name: commit.message,
      nameStyle: commit.isUnpushed
          ? AppTextStyle.body.copyWith(color: primary)
          : null,
      note: [
        commit.author,
        commit.date.toSecond,
        commit.hash,
        if (commit.isUnpushed) _notPushed,
      ].join('\n'),
      trailing: [
        if (commit.isUnpushed)
          Icon(
            Icons.arrow_circle_up,
            size: AppIconSize.small,
            color: primary,
            semanticLabel: _notPushed,
          ),
        Text(
          '${commit.date.timeAgo()} · $shortHash',
          style: AppTextStyle.secondary(context),
        ),
      ],
    );
  }
}
