import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/models/set_toggle.dart';
import 'package:fide/panels/left/git_commit_box.dart';
import 'package:fide/panels/left/git_commit_row.dart';
import 'package:fide/panels/left/git_file_row.dart';
import 'package:fide/panels/left/git_sync_bar.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/widget_services/project_git_actions.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/header_actions.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/panel_scroll_view.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:fide/widgets/split_panes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Git tab: the repository of the project at [projectPath], its
/// changes to stage, commit, push and pull, and their diffs.
class GitPanel extends ConsumerStatefulWidget {
  /// The project whose repository is shown.
  final String projectPath;

  /// Creates the panel for the project at [projectPath].
  const GitPanel({super.key, required this.projectPath});

  @override
  ConsumerState<GitPanel> createState() => _GitPanelState();
}

class _GitPanelState extends ConsumerState<GitPanel> {
  /// Title of the changes not staged, and of their pane while there are
  /// none; each title also names its pane.
  static const String _changesTitle = GitStrings.gitChanges;

  /// Title of the files with a merge conflict.
  static const String _conflictsTitle = GitStrings.gitConflicts;

  /// Title of the staged changes.
  static const String _stagedTitle = GitStrings.stagedChanges;

  /// Title of the untracked files.
  static const String _untrackedTitle = GitStrings.untracked;

  /// Title of the recent commits.
  static const String _commitsTitle = GitStrings.recentCommits;

  /// Names the split of the changes and the recent commits.
  static const String _splitId = 'git';

  /// Hashes of the recent commits opened, showing their details and files.
  final Set<String> _openCommits = {};

  /// The repository the panel shows and acts on.
  GitRepoController get _repo =>
      ref.read(gitRepoControllerProvider(widget.projectPath).notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void didUpdateWidget(GitPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projectPath != widget.projectPath) {
      _refresh();
    }
  }

  /// Reloads the repository and fetches from the remote, so Pull shows
  /// commits that arrived there: File › Refresh Git Status.
  void _refresh() {
    if (mounted) refreshProjectGitStatus(ref);
  }

  /// Runs a Git [action] on the repository and shows its [outcome] as
  /// success or failure; the repository reloads itself.
  Future<void> _runGitAction(
    Future<void> Function(GitRepoController) action,
    GitOutcome outcome,
  ) => runGitAction(context, () => action(_repo), outcome);

  Future<void> _stageFiles(List<String> files) =>
      _runGitAction((repo) => repo.stage(files), GitMessages.stage);

  Future<void> _unstageFiles(List<String> files) =>
      _runGitAction((repo) => repo.unstage(files), GitMessages.unstage);

  /// Handles `_discardChanges`.
  Future<void> _discardChanges(List<String> files) async {
    final confirmed = await MessageBox.confirm(
      context,
      title: AppStrings.discardChanges,
      message: GitStrings.discardChangesQuestion(files),
      confirmLabel: AppStrings.discard,
    );

    if (!confirmed || !mounted) return;

    await _runGitAction((repo) => repo.discard(files), GitMessages.discard);
  }

  @override
  Widget build(BuildContext context) {
    return ref
        .watch(gitRepoControllerProvider(widget.projectPath))
        .when(
          loading: () => const LoadingPlaceholder(),
          error: (error, _) =>
              EmptyState.error(message: GitMessages.describeLoadError(error)),
          data: _buildRepo,
        );
  }

  /// The panel for the loaded [repo]: sync and commit actions above its
  /// changed files and recent commits.
  Widget _buildRepo(GitRepoState repo) {
    final status = repo.status;
    return Column(
      children: [
        HeaderBar(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.medium,
            children: [
              GitSyncBar(
                projectPath: widget.projectPath,
                repo: repo,
                onRefresh: _refresh,
              ),
              if (status.staged.isNotEmpty)
                GitCommitBox(
                  // A box per project, so another's draft never shows here
                  key: ValueKey(widget.projectPath),
                  projectPath: widget.projectPath,
                  hasConflicts: status.hasConflicts,
                  canAmend: repo.canAmend,
                ),
            ],
          ),
        ),
        Expanded(child: _buildPanes(repo)),
      ],
    );
  }

  /// Each section of [repo] a pane: the changes, then the history.
  Widget _buildPanes(GitRepoState repo) {
    final status = repo.status;
    return SplitPanes(
      id: _splitId,
      panes: [
        if (!status.hasChanges)
          _sectionPane(_changesTitle, const EmptyLabel(GitStrings.noChanges)),
        // Conflicts first, as no commit can be made until they are
        // resolved; staging a file marks it so
        if (status.hasConflicts)
          _buildFilePane(
            _conflictsTitle,
            status.conflicted,
            kindOf: (_) => GitFileStatus.updated,
            root: repo.root,
            stats: repo.unstagedStats,
            onStage: _stageFiles,
            onUnstage: null,
          ),
        if (status.staged.isNotEmpty)
          _buildFilePane(
            _stagedTitle,
            status.staged,
            kindOf: (file) => status.stagedKinds[file] ?? GitFileStatus.added,
            movedFrom: status.stagedMovedFrom,
            root: repo.root,
            stats: repo.stagedStats,
            onStage: null,
            onUnstage: _unstageFiles,
            canDiscard: false,
            onDiscard: _discardChanges,
          ),
        if (status.unstaged.isNotEmpty)
          _buildFilePane(
            _changesTitle,
            status.unstaged,
            kindOf: (file) =>
                status.unstagedKinds[file] ?? GitFileStatus.modified,
            movedFrom: status.unstagedMovedFrom,
            root: repo.root,
            stats: repo.unstagedStats,
            onStage: _stageFiles,
            onUnstage: null,
            canDiscard: true,
            onDiscard: _discardChanges,
          ),
        // Untracked files are new, so they read as added
        if (status.untracked.isNotEmpty)
          _buildFilePane(
            _untrackedTitle,
            status.untracked,
            kindOf: (_) => GitFileStatus.added,
            root: repo.root,
            stats: repo.unstagedStats,
            onStage: _stageFiles,
            onUnstage: null,
            canDiscard: true,
            onDiscard: _discardChanges,
          ),
        _sectionPane(
          _commitsTitle,
          repo.commits.isEmpty
              ? const EmptyLabel(GitStrings.noCommitsYet)
              : Column(
                  children: [
                    for (final commit in repo.commits)
                      CommitRow(
                        commit,
                        key: ValueKey(commit.hash),
                        repoRoot: repo.root,
                        isExpanded: _openCommits.contains(commit.hash),
                        onToggle: () =>
                            setState(() => _openCommits.toggle(commit.hash)),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  /// The pane [title] heads, showing [child], with [rightWidget] and
  /// [count] in its header; the title names the pane too. [isScrollable] when [child]
  /// scrolls itself, as a lazy list does.
  static SplitPane _sectionPane(
    String title,
    Widget child, {
    Widget? rightWidget,
    int? count,
    bool isScrollable = false,
  }) => SplitPane.section(
    title,
    SectionPanel(
      title: title,
      rightWidget: rightWidget,
      count: count,
      isScrollable: isScrollable,
      child: child,
    ),
  );

  /// The pane of [files], paths from the repository's top folder [root],
  /// titled [titleText]: each file is colored
  /// by the change [kindOf] reports and shows its +/- line counts from
  /// [stats], a renamed one with where it moved from in [movedFrom], with
  /// the stage, unstage and discard actions that apply.
  SplitPane _buildFilePane(
    String titleText,
    List<String> files, {
    required String root,
    required GitFileStatus Function(String) kindOf,
    Map<String, String> movedFrom = const {},
    required Map<String, GitDiffStats> stats,
    Function(List<String>)? onStage,
    Function(List<String>)? onUnstage,
    bool canDiscard = false,
    Function(List<String>)? onDiscard,
  }) {
    // Build right widget with action buttons
    final rightWidget = HeaderActions(
      children: [
        if (onStage != null)
          CompactTextButton(
            icon: AppIcon.add,
            onPressed: () => onStage(files),
            label: GitStrings.stageAll,
          ),
        if (onUnstage != null)
          CompactTextButton(
            icon: AppIcon.remove,
            onPressed: () => onUnstage(files),
            label: GitStrings.unstageAll,
          ),
        if (canDiscard && onDiscard != null)
          CompactTextButton(
            icon: AppIcon.discard,
            onPressed: () => onDiscard(files),
            label: GitStrings.discardAll,
          ),
      ],
    );

    // Only the rows in view are built: untracked files can be hundreds;
    // as tall as its rows when they are few, so the pane gives the rest
    // of its room to the others
    final contentWidget = PanelScrollView.builder(
      inDialog: true,
      sections: [
        [
          for (final file in files)
            (_ /*context*/) => GitFileRow(
              key: ValueKey(file),
              repoRoot: root,
              path: file,
              status: kindOf(file),
              movedFrom: movedFrom[file],
              stats: stats[file],
              // A conflict is resolved in the file's text, not in its diff
              onTap: (item) => kindOf(file) == GitFileStatus.updated
                  ? openItem(ref.read, item)
                  : openFileDiff(ref.read, item),
              actions: [
                if (onStage != null)
                  CompactIconButton(
                    icon: AppIcon.add,
                    onPressed: () => onStage([file]),
                    tooltip: GitStrings.stage,
                  ),
                if (onUnstage != null)
                  CompactIconButton(
                    icon: AppIcon.remove,
                    onPressed: () => onUnstage([file]),
                    tooltip: GitStrings.unstage,
                  ),
                if (canDiscard && onDiscard != null)
                  CompactIconButton(
                    icon: AppIcon.discard,
                    onPressed: () => onDiscard([file]),
                    tooltip: AppStrings.discardChanges,
                  ),
              ],
            ),
        ],
      ],
    );

    return _sectionPane(
      titleText,
      contentWidget,
      rightWidget: rightWidget,
      count: files.length,
      isScrollable: true,
    );
  }
}
