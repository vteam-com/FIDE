import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/relative_time.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/git_commit_providers.dart';
import 'package:fide/services/git_service.dart';
import 'package:fide/widget_services/selected_file_builder.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/detail_row.dart';
import 'package:fide/widgets/diff_counter.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/filename_widget.dart';
import 'package:fide/widgets/loading_indicator.dart';
import 'package:fide/widgets/open_url.dart';
import 'package:fide/widgets/tree_branch.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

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
            '${commit.date.timeAgo()} · $shortHash',
            style: AppTextStyle.secondary(context),
          ),
        ],
        actions: [
          if (remote != null)
            CompactIconButton(
              icon: Icons.open_in_new,
              tooltip: 'Open on ${remote.siteName}',
              onPressed: () => openUrl(context, remote.commitUrl(commit.hash)),
            ),
        ],
      ),
      children: isExpanded ? [_details(), _files(ref)] : const [],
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
      AsyncData(:final value) when value.isEmpty => const EmptyLabel(
        'No files changed',
      ),
      AsyncData(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final file in value) _file(ref, file)],
      ),
      AsyncError() => const EmptyLabel('Could not read the files changed'),
      _ => const LoadingIndicator(),
    };
  }

  /// The row of [file], as the Changes pane shows a file.
  Widget _file(WidgetRef ref, GitCommitFile file) {
    final origin = file.stats?.movedFrom;
    final item = FileSystemItem.fromPath(
      p.join(projectPath, file.path),
      gitStatus: file.status,
      movedFrom: origin == null ? null : p.join(projectPath, origin),
    );
    final isDeleted = file.status == GitFileStatus.deleted;
    return SelectedFileBuilder(
      path: item.path,
      builder: (_, isSelected) => FileNameWidget(
        fileItem: item,
        isSelected: isSelected,
        showGitBadge: false,
        showPath: true,
        rootPath: projectPath,
        trailing: DiffCounter(gitStats: file.stats),
        onTap: isDeleted ? null : () => openItem(ref.read, item),
      ),
    );
  }
}
