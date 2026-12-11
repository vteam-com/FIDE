import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/git_commit.dart';
import 'package:fide/models/git_commit_file.dart';
import 'package:fide/models/git_file_status.dart';
import 'package:fide/models/relative_time.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/left/git_file_row.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/git_commit_providers.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/detail_row.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/expansion_chevron.dart';
import 'package:fide/widgets/loading_indicator.dart';
import 'package:fide/widgets/open_on_site_button.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_indent.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// One commit of the Recent Commits list: who made it as their initials
/// before its subject, then how long ago and its short hash; a commit
/// still waiting to be pushed is in the primary color, with an upload
/// glyph. Selecting it opens it: its full subject, author, date and hash,
/// the files it changed, and Open on the remote's site.
class CommitRow extends ConsumerWidget {
  /// Creates the row of [commit], in the repository at [projectPath].
  const CommitRow(
    this.commit, {
    super.key,
    required this.projectPath,
    required this.isExpanded,
    required this.onToggle,
  });

  /// What the tooltip says of a commit the upstream branch lacks.
  static const String _notPushed = 'Not pushed yet';

  /// The commit shown.
  final GitCommit commit;

  /// Whether the row is open, showing the commit's details and files.
  final bool isExpanded;

  /// Opens or closes the row.
  final VoidCallback onToggle;

  /// The repository's folder.
  final String projectPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final primary = Theme.of(context).colorScheme.primary;
    final shortHash = commit.hash.substring(0, AppMetric.gitHashShortLength);
    final remote = isExpanded
        ? ref.watch(gitRemoteProvider(projectPath)).value
        : null;
    return TreeBranch(
      isExpanded: isExpanded,
      header: TreeRow(
        // The chevron every row that opens shows, then who made it, at a
        // fixed width, so every subject starts at the same place
        icon: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.tiny,
          children: [
            ExpansionChevron(isExpanded: isExpanded),
            SizedBox(
              width: AppSize.compactControl,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: BadgeStatus.tone(
                  StatusTone.neutral,
                  text: commit.authorInitials,
                ),
              ),
            ),
          ],
        ),
        name: commit.message,
        nameStyle: commit.isUnpushed
            ? AppTextStyle.body.copyWith(color: primary)
            : null,
        highlighted: isExpanded,
        onTap: onToggle,
        trailing: [
          if (commit.isUnpushed)
            Icon(
              Icons.arrow_circle_up,
              size: AppIconSize.small,
              color: primary,
              semanticLabel: _notPushed,
            ),
          Text(
            '${commit.date.timeAgo()}${AppStrings.factSeparator}$shortHash',
            style: AppTextStyle.secondary(context),
          ),
        ],
        actions: [
          if (remote != null)
            OpenOnSiteButton(
              site: remote.siteName,
              url: remote.commitUrl(commit.hash),
            ),
        ],
      ),
      children: isExpanded
          ? [TreeIndent(child: _details()), _files(ref)]
          : const [],
    );
  }

  /// The commit's full subject, author, date and hash.
  Widget _details() => Padding(
    padding: AppPadding.listItem,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.tiny,
      children: [
        SelectableText(commit.message, style: AppTextStyle.body),
        DetailRow('Author', commit.author),
        DetailRow('Date', commit.date.toSecond),
        DetailRow('Commit', commit.hash),
        if (commit.isUnpushed) DetailRow('Status', _notPushed),
      ],
    ),
  );

  /// The files the commit changed, each colored by how, with its line
  /// counts; selecting one opens it, but for a file the commit deleted.
  Widget _files(WidgetRef ref) {
    final files = ref.watch(
      gitCommitFilesProvider((root: projectPath, hash: commit.hash)),
    );
    return switch (files) {
      AsyncData(:final value) when value.isEmpty => const TreeIndent(
        child: EmptyLabel('No files changed'),
      ),
      AsyncData(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final file in value) _file(ref, file)],
      ),
      AsyncError(:final error) => TreeIndent(
        child: StatusIndicator.tone(
          StatusTone.error,
          label: 'Could not read the files changed: $error',
        ),
      ),
      _ => const TreeIndent(
        child: LoadingIndicator(message: 'Reading the files changed…'),
      ),
    };
  }

  /// The row of [file], as the Changes pane shows a file.
  Widget _file(WidgetRef ref, GitCommitFile file) => GitFileRow(
    projectPath: projectPath,
    path: file.path,
    status: file.status,
    movedFrom: file.stats?.movedFrom,
    stats: file.stats,
    onTap: file.status == GitFileStatus.deleted
        ? null
        : (item) => openItem(ref.read, item),
  );
}
