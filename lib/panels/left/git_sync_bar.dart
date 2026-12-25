import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/widget_services/project_git_actions.dart';
import 'package:fide/widgets/refresh_button.dart';
import 'package:fide/widgets/task_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Git tab's network row: Pull, then Push, as one pulls before
/// pushing, and the refresh at its end, for the repository at
/// [projectPath] in its state [repo].
class GitSyncBar extends ConsumerWidget {
  /// The project whose repository syncs.
  final String projectPath;

  /// The repository's state.
  final GitRepoState repo;

  /// Reloads the repository and fetches from the remote.
  final VoidCallback onRefresh;

  /// Creates the row of the repository at [projectPath].
  const GitSyncBar({
    super.key,
    required this.projectPath,
    required this.repo,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    GitRepoController controller() =>
        ref.read(gitRepoControllerProvider(projectPath).notifier);
    return Row(
      spacing: AppSpacing.medium,
      children: [
        _syncButton(
          activity: GitActivity.pull,
          label: GitStrings.pull,
          pending: repo.behind,
          idleIcon: Icons.cloud_download_outlined,
          pendingIcon: Icons.cloud_download,
          onPressed: () =>
              runGitAction(context, controller().pull, GitMessages.pull),
        ),
        _syncButton(
          activity: GitActivity.push,
          label: GitStrings.push,
          pending: repo.ahead,
          idleIcon: Icons.cloud_upload_outlined,
          pendingIcon: Icons.cloud_upload,
          onPressed: () =>
              runGitAction(context, controller().push, GitMessages.push),
        ),
        const Spacer(),
        RefreshButton(
          busy: repo.activity == GitActivity.refresh,
          onPressed: repo.activity == null ? onRefresh : null,
          shortcut: AppShortcut.refreshGitStatus,
          tooltip: AppStrings.refreshGitStatus,
        ),
      ],
    );
  }

  /// Pull or Push, [activity] of the repository, named by [label] beside
  /// its icon: an outline [idleIcon] while there is nothing to move, a
  /// solid [pendingIcon] on the accent color while [pending] commits wait,
  /// with the count in the tooltip; the ring around its icon spins while
  /// it runs, and it is disabled while another network action does.
  Widget _syncButton({
    required GitActivity activity,
    required String label,
    required int pending,
    required IconData idleIcon,
    required IconData pendingIcon,
    required VoidCallback onPressed,
  }) {
    final hasPending = pending > 0;
    return TaskButton(
      icon: hasPending ? pendingIcon : idleIcon,
      label: label,
      prominent: hasPending,
      running: repo.activity == activity,
      onRun: repo.activity == null ? onPressed : null,
      tooltip: hasPending
          ? '$label ${pending.count(AppStrings.commitNoun)}'
          : label,
    );
  }
}
