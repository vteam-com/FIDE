import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/relative_time.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/git_service.dart';
import 'package:fide/widget_services/selected_file_builder.dart';
import 'package:fide/widgets/app_text_field.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/diff_counter.dart';
import 'package:fide/widgets/empty_label.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/filename_widget.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/loading_indicator.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/refresh_button.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:fide/widgets/section_panel.dart';
import 'package:fide/widgets/split_pane.dart';
import 'package:fide/widgets/split_panes.dart';
import 'package:fide/widgets/task_button.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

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
  /// Start of the message shown when the AI commit message fails.
  static const String _aiMessagePrefix = 'AI commit message: ';

  /// Glyph of Discard, for one file and for a whole section alike.
  static const IconData _discardIcon = Icons.undo;

  /// Title of the changes not staged, and of their pane while there are
  /// none; each title also names its pane.
  static const String _changesTitle = 'Changes';

  /// Title of the files with a merge conflict.
  static const String _conflictsTitle = 'Conflicts';

  /// Title of the staged changes.
  static const String _stagedTitle = 'Staged Changes';

  /// Title of the untracked files.
  static const String _untrackedTitle = 'Untracked';

  /// Title of the recent commits.
  static const String _commitsTitle = 'Recent Commits';

  /// Names the split of the changes and the recent commits.
  static const String _splitId = 'git';

  final TextEditingController _commitController = TextEditingController();
  bool _isCommitting = false;

  /// Stops the AI writing the commit message; null while it isn't.
  AiCancelToken? _messageCancel;

  /// Whether the AI is writing the commit message.
  bool get _isWritingMessage => _messageCancel != null;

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
  /// commits that arrived there, as File › Refresh Status does.
  void _refresh() {
    if (mounted) _repo.refresh();
  }

  /// Runs a Git [action] on the repository and shows its [outcome] as
  /// success or failure; the repository reloads itself.
  Future<void> _runGitAction(
    Future<void> Function(GitRepoController) action,
    GitOutcome outcome,
  ) async {
    try {
      await action(_repo);
      if (mounted) {
        MessageBox.showSuccess(context, outcome.succeeded);
      }
    } on GitException catch (e) {
      if (mounted) {
        MessageBox.showError(context, e.explain(outcome.failed));
      }
    }
  }

  Future<void> _stageFiles(List<String> files) =>
      _runGitAction((repo) => repo.stage(files), GitMessages.stage);

  Future<void> _unstageFiles(List<String> files) =>
      _runGitAction((repo) => repo.unstage(files), GitMessages.unstage);

  /// Pull or Push, [activity] of [repo], named by [label] beside its icon:
  /// an outline [idleIcon] while there is nothing to move, a solid
  /// [pendingIcon] on the accent color while [pending] commits wait, with
  /// the count in the tooltip; the ring around its icon spins while it
  /// runs, and it is disabled while another network action does.
  Widget _buildSyncButton(
    GitRepoState repo, {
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
      tooltip: hasPending ? '$label ${pending.count('commit')}' : label,
    );
  }

  /// Fills the commit message with one the AI writes from the staged
  /// changes, until [_stopWritingMessage].
  Future<void> _writeCommitMessage() async {
    final cancel = AiCancelToken();
    setState(() => _messageCancel = cancel);
    try {
      final message = await ref
          .read(gitRepoControllerProvider(widget.projectPath).notifier)
          .writeCommitMessage(cancel);
      if (mounted && message.isNotEmpty) _commitController.text = message;
    } on AiCancelledException {
      // Stopped by the user: the message stays as it was
    } catch (e) {
      if (mounted) MessageBox.showError(context, '$_aiMessagePrefix$e');
    } finally {
      if (mounted) setState(() => _messageCancel = null);
    }
  }

  /// Stops the AI writing the commit message.
  void _stopWritingMessage() => _messageCancel?.cancel();

  /// Commits the staged changes with the entered message.
  Future<void> _commit() async {
    if (_commitController.text.isEmpty) return;
    await _runCommitAction(
      (repo, message) => repo.commit(message),
      GitMessages.commit,
    );
  }

  /// Amends the last commit with the staged changes, rewording it when a
  /// message was entered.
  Future<void> _amend() => _runCommitAction(
    (repo, message) => repo.amend(message),
    GitMessages.amend,
  );

  /// Runs a commit-like [action] with the entered message, clearing the
  /// field and showing the spinner while it runs; shows its [outcome].
  Future<void> _runCommitAction(
    Future<void> Function(GitRepoController, String) action,
    GitOutcome outcome,
  ) async {
    setState(() => _isCommitting = true);
    try {
      final message = _commitController.text;
      _commitController.clear();
      await _runGitAction((repo) => action(repo, message), outcome);
    } finally {
      if (mounted) {
        setState(() => _isCommitting = false);
      }
    }
  }

  Future<void> _push() =>
      _runGitAction((repo) => repo.push(), GitMessages.push);

  Future<void> _pull() =>
      _runGitAction((repo) => repo.pull(), GitMessages.pull);

  /// Handles `_discardChanges`.
  Future<void> _discardChanges(List<String> files) async {
    final confirmed = await MessageBox.confirm(
      context,
      title: 'Discard Changes',
      message: files.length == 1
          ? 'Discard changes to "${files.first}"?\n\nThis action cannot be undone.'
          : 'Discard changes to ${files.length} files?\n\nThis action cannot be undone.',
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
          loading: () => const LoadingIndicator(),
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
        // Header
        HeaderBar(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.medium,
            children: [
              Row(
                spacing: AppSpacing.medium,
                children: [
                  _buildSyncButton(
                    repo,
                    activity: GitActivity.pull,
                    label: 'Pull',
                    pending: repo.behind,
                    idleIcon: Icons.cloud_download_outlined,
                    pendingIcon: Icons.cloud_download,
                    onPressed: _pull,
                  ),
                  _buildSyncButton(
                    repo,
                    activity: GitActivity.push,
                    label: 'Push',
                    pending: repo.ahead,
                    idleIcon: Icons.cloud_upload_outlined,
                    pendingIcon: Icons.cloud_upload,
                    onPressed: _push,
                  ),
                  const Spacer(),
                  RefreshButton(
                    busy: repo.activity == GitActivity.refresh,
                    onPressed: repo.activity == null ? _refresh : null,
                    shortcut: AppShortcut.refreshGitStatus,
                  ),
                ],
              ),

              if (status.staged.isNotEmpty)
                Column(
                  spacing: AppSpacing.medium,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CallbackShortcuts(
                      bindings: {
                        const SingleActivator(LogicalKeyboardKey.escape):
                            _stopWritingMessage,
                      },
                      child: AppTextField(
                        controller: _commitController,
                        hintText: _isWritingMessage
                            ? 'Writing commit message… Esc to stop'
                            : 'Enter commit message…',
                        maxLines: AppMetric.aiInputMaxLines,
                        readOnly: _isWritingMessage,
                        trailing: TaskButton(
                          icon: AppIcon.ai,
                          tooltip: 'Write commit message with AI',
                          running: _isWritingMessage,
                          onRun: _writeCommitMessage,
                          onStop: _stopWritingMessage,
                        ),
                      ),
                    ),
                    // A merge conflict left unresolved blocks every commit
                    Tooltip(
                      message: status.hasConflicts
                          ? AppStrings.resolveConflictsBeforeCommit
                          : '',
                      child: Row(
                        spacing: AppSpacing.medium,
                        children: [
                          PrimaryButton(
                            busy: _isCommitting,
                            onPressed: _isWritingMessage || status.hasConflicts
                                ? null
                                : _commit,
                            label: 'Commit',
                          ),
                          if (repo.canAmend)
                            SecondaryButton(
                              onPressed:
                                  _isCommitting ||
                                      _isWritingMessage ||
                                      status.hasConflicts
                                  ? null
                                  : _amend,
                              label: 'Amend',
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),

        // Each section a pane: the changes, then the history
        Expanded(
          child: SplitPanes(
            id: _splitId,
            panes: [
              if (!status.hasChanges)
                _sectionPane(_changesTitle, const EmptyLabel('No changes')),
              // Conflicts first, as no commit can be made until they are
              // resolved; staging a file marks it so
              if (status.hasConflicts)
                _buildFilePane(
                  _conflictsTitle,
                  status.conflicted,
                  kindOf: (_) => GitFileStatus.updated,
                  stats: repo.unstagedStats,
                  onStage: _stageFiles,
                  onUnstage: null,
                ),
              if (status.staged.isNotEmpty)
                _buildFilePane(
                  _stagedTitle,
                  status.staged,
                  kindOf: (file) =>
                      status.stagedKinds[file] ?? GitFileStatus.added,
                  movedFrom: status.stagedMovedFrom,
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
                  stats: repo.unstagedStats,
                  onStage: _stageFiles,
                  onUnstage: null,
                  canDiscard: true,
                  onDiscard: _discardChanges,
                ),
              _sectionPane(
                _commitsTitle,
                repo.commits.isEmpty
                    ? const EmptyLabel('No commits yet')
                    : Column(
                        children: repo.commits.map(_buildCommitTile).toList(),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// One recent commit: a solid primary-colored upload glyph marks a
  /// commit still waiting to be pushed; the subtitle gives its short hash
  /// and age, with the exact date on hover.
  Widget _buildCommitTile(GitCommit commit) {
    final primary = Theme.of(context).colorScheme.primary;
    return TreeRow(
      icon: Icon(
        commit.isUnpushed ? Icons.arrow_circle_up : Icons.commit,
        size: AppIconSize.medium,
        color: commit.isUnpushed ? primary : null,
      ),
      name: commit.message,
      nameStyle: commit.isUnpushed
          ? AppTextStyle.body.copyWith(color: primary)
          : null,
      note: commit.isUnpushed
          ? 'Not pushed yet · ${commit.date}'
          : '${commit.date}',
      trailing: [
        Text(
          '${commit.hash.substring(0, AppMetric.gitHashShortLength)}'
          ' · ${commit.date.timeAgo()}',
          style: AppTextStyle.secondary(context),
        ),
      ],
    );
  }

  /// The pane [title] heads, showing [child], with [rightWidget] in its
  /// header; the title names the pane too.
  static SplitPane _sectionPane(
    String title,
    Widget child, {
    Widget? rightWidget,
  }) => SplitPane.section(
    title,
    SectionPanel(title: title, rightWidget: rightWidget, child: child),
  );

  /// The pane of [files] titled [titleText]: each file is colored
  /// by the change [kindOf] reports and shows its +/- line counts from
  /// [stats], a renamed one with where it moved from in [movedFrom], with
  /// the stage, unstage and discard actions that apply.
  SplitPane _buildFilePane(
    String titleText,
    List<String> files, {
    required GitFileStatus Function(String) kindOf,
    Map<String, String> movedFrom = const {},
    required Map<String, GitDiffStats> stats,
    Function(List<String>)? onStage,
    Function(List<String>)? onUnstage,
    bool canDiscard = false,
    Function(List<String>)? onDiscard,
  }) {
    // Build right widget with action buttons
    final rightWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onStage != null)
          CompactTextButton(
            icon: Icons.add,
            onPressed: () => onStage(files),
            label: 'Stage All',
          ),
        if (onUnstage != null)
          CompactTextButton(
            icon: Icons.remove,
            onPressed: () => onUnstage(files),
            label: 'Unstage All',
          ),
        if (canDiscard && onDiscard != null)
          CompactTextButton(
            icon: _discardIcon,
            onPressed: () => onDiscard(files),
            label: 'Discard All',
          ),
      ],
    );

    // Build content widget with file list
    final contentWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: files.map((file) {
        final filePath = p.join(widget.projectPath, file);
        final origin = movedFrom[file];
        // Porcelain lists an untracked folder as one entry ending in '/'
        final item = FileSystemItem.fromPath(
          filePath,
          isDirectory: file.endsWith('/'),
          gitStatus: kindOf(file),
          movedFrom: origin == null ? null : p.join(widget.projectPath, origin),
        );

        // Selecting a file rebuilds its row and the one it leaves, not the
        // whole list
        return SelectedFileBuilder(
          path: item.path,
          builder: (_, isSelected) => FileNameWidget(
            fileItem: item,
            isSelected: isSelected,
            showGitBadge: false,
            showPath: true,
            rootPath: widget.projectPath,
            trailing: DiffCounter(gitStats: stats[file]),
            onTap: () => openFileDiff(ref.read, item),
            actions: [
              if (onStage != null)
                CompactIconButton(
                  icon: Icons.add,
                  onPressed: () => onStage([file]),
                  tooltip: 'Stage',
                ),
              if (onUnstage != null)
                CompactIconButton(
                  icon: Icons.remove,
                  onPressed: () => onUnstage([file]),
                  tooltip: 'Unstage',
                ),
              if (canDiscard && onDiscard != null)
                CompactIconButton(
                  icon: _discardIcon,
                  onPressed: () => onDiscard([file]),
                  tooltip: 'Discard Changes',
                ),
            ],
          ),
        );
      }).toList(),
    );

    return _sectionPane(titleText, contentWidget, rightWidget: rightWidget);
  }

  @override
  void dispose() {
    _messageCancel?.cancel();
    _commitController.dispose();
    super.dispose();
  }
}
