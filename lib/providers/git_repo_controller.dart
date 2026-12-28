import 'dart:async';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/git_commit.dart';
import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/models/git_status.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/git_diff_stats_provider.dart';
import 'package:fide/providers/keep_while_open.dart';
import 'package:fide/providers/saves_paused.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/git_work_tree.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'git_repo_controller.git_activity.dart';
part 'git_repo_controller.git_messages.dart';
part 'git_repo_controller.git_outcome.dart';
part 'git_repo_controller.git_repo_state.dart';

/// The Git state of the repository at a project path, loaded once read
/// and kept while that project is open, so the Git tab's badges follow it from the other tabs and
/// its work survives switching tabs; reloaded after saves, file changes
/// and Git actions. A folder that isn't a repository fails without
/// retrying.
final gitRepoControllerProvider = AsyncNotifierProvider.autoDispose
    .family<GitRepoController, GitRepoState, String>(
      GitRepoController.new,
      retry: (_, _) => null,
    );

/// Loads a repository's [GitRepoState] and runs the Git actions the Git
/// panel offers on it.
class GitRepoController extends AsyncNotifier<GitRepoState> {
  /// Creates the controller of the repository at [projectPath].
  GitRepoController(this.projectPath);

  /// Folder of the project, the repository's top folder or one below it.
  final String projectPath;

  /// The repository's top folder, where Git's paths start and its actions
  /// run; the project's folder until the state is loaded.
  String get _root => state.value?.root ?? projectPath;

  /// The network action running now, which every state loaded meanwhile
  /// carries.
  GitActivity? _activity;

  /// The reload running now, if any.
  Future<void>? _reloading;

  /// Whether a reload was asked for after the running one started.
  bool _reloadPending = false;

  @override
  Future<GitRepoState> build() {
    keepWhileOpen(ref, projectPath);
    // Files saved or changed on disk: the changes listed may be stale. A
    // save also updates the tree a moment later: both read Git once
    whenSavesPause(
      ref,
      reload,
      revisions: [savedFilesRevisionProvider, projectTreeRevisionProvider],
    );
    return _load();
  }

  /// Reads the repository again, keeping the current state on show until
  /// the new one is ready.
  ///
  /// Reloads never overlap: one asked for while another runs starts when
  /// it ends, shared by every request made meanwhile. The future completes
  /// once a reload started after the call has finished.
  Future<void> reload() {
    _reloadPending = true;
    return _reloading ??= _reloadWhilePending();
  }

  /// Reloads until no reload is pending.
  Future<void> _reloadWhilePending() async {
    try {
      while (_reloadPending && ref.mounted) {
        _reloadPending = false;
        final next = await AsyncValue.guard(_load);
        if (ref.mounted) state = next;
      }
    } finally {
      _reloading = null;
    }
  }

  /// Reloads, then fetches from the remote and reloads again so
  /// [GitRepoState.behind] counts commits that arrived there; the fetch
  /// needs the network, so only an explicit refresh runs it.
  ///
  /// The editor's line counts are read again too, with which repository
  /// each file is in: the repository may just have been initialized.
  Future<void> refresh() => _run(GitActivity.refresh, () async {
    invalidateGitDiffStats(ref, repositories: true);
    await reload();
    if (!ref.mounted) return;
    if (await ref.read(gitHistoryProvider).fetch(projectPath)) {
      await reload();
    }
  });

  /// A commit message the AI writes from the staged changes, in the style
  /// of the project's recent ones; empty when it writes none. Throws an `AiCancelledException` when [cancel] stops
  /// it, and a [GitException] worded for the user when the staged changes
  /// can't be read.
  Future<String> writeCommitMessage(AiCancelToken cancel) async {
    final String diff;
    try {
      diff = await ref.read(gitDiffsProvider).stagedDiff(_root);
    } on GitException catch (e) {
      throw GitException(
        e.command,
        ReadableError.failed(GitMessages.readStagedDiff, e),
      );
    }
    // The project's recent messages show the model its style
    final recent = await ref
        .read(gitHistoryProvider)
        .recentCommits(_root, count: AppMetric.aiCommitStyleExamples);
    cancel.throwIfCancelled();
    return ref
        .read(commitMessageWriterProvider)
        .write(
          diff,
          examples: [for (final commit in recent) commit.message],
          cancel: cancel,
        );
  }

  /// Stages [files]; a moved one with the deletion of where it moved from,
  /// so the index records the move.
  Future<void> stage(List<String> files) => _mutate(
    (git) => git.stage(
      _root,
      _withOrigins(files, (status) => status.unstagedMovedFrom),
    ),
  );

  /// Stages [content] as the text of the file at the absolute [filePath],
  /// some of its changes staged and not the others.
  Future<void> stageContent(String filePath, String content) => _mutate(
    (git) => git.stageContent(
      _root,
      ProjectPaths(_root).relativeOf(filePath),
      content,
    ),
  );

  /// Unstages [files]; a renamed one with where it moved from, which comes
  /// back to the index.
  Future<void> unstage(List<String> files) => _mutate(
    (git) => git.unstage(
      _root,
      _withOrigins(files, (status) => status.stagedMovedFrom),
    ),
  );

  /// Discards the changes to [files]; untracked files are deleted, and a
  /// moved one goes back where it moved from.
  Future<void> discard(List<String> files) => _mutate(
    (git) => git.discard(
      _root,
      _withOrigins(files, (status) => status.unstagedMovedFrom),
    ),
  );

  /// [files], each moved one followed by the path it moved from in the
  /// [movedFrom] map of the loaded status, so an action on a move covers
  /// both its ends.
  List<String> _withOrigins(
    List<String> files,
    Map<String, String> Function(GitStatus status) movedFrom,
  ) {
    final status = state.value?.status;
    if (status == null) return files;
    final origins = movedFrom(status);
    return [
      for (final file in files) ...[file, ?origins[file]],
    ];
  }

  /// Commits the staged changes with [message].
  Future<void> commit(String message) =>
      _mutate((git) => git.commit(_root, message));

  /// Amends the last commit with the staged changes, rewording it unless
  /// [message] is empty.
  Future<void> amend(String message) =>
      _mutate((git) => git.amend(_root, message));

  /// Pushes local commits.
  Future<void> push() =>
      _run(GitActivity.push, () => _mutate((git) => git.push(_root)));

  /// Pulls remote commits.
  Future<void> pull() =>
      _run(GitActivity.pull, () => _mutate((git) => git.pull(_root)));

  /// Status, then everything derived from it, of the repository.
  Future<GitRepoState> _load() async {
    final history = ref.read(gitHistoryProvider);
    final reader = ref.read(gitStatusReaderProvider);
    // Git lists paths from the repository's top folder, which may sit
    // above the project's, as in a monorepo: everything runs from there
    final root =
        (await reader.repoLocation(projectPath))?.topAbove(projectPath) ??
        projectPath;
    final status = await reader.status(root);
    final (commits, canAmend, counts, stats) = await (
      history.recentCommits(root),
      history.canAmend(root),
      history.syncCounts(root),
      ref.read(gitDiffStatsReaderProvider).changeStats(root, status),
    ).wait;
    return GitRepoState(
      root: root,
      status: status,
      commits: commits,
      stagedStats: stats.staged,
      unstagedStats: stats.unstaged,
      ahead: counts.ahead,
      behind: counts.behind,
      canAmend: canAmend,
      activity: _activity,
    );
  }

  /// Runs [action] as [activity], which the state shows meanwhile; does
  /// nothing while another network action runs.
  Future<void> _run(
    GitActivity activity,
    Future<void> Function() action,
  ) async {
    if (_activity != null) return;
    _showActivity(activity);
    try {
      await action();
    } finally {
      _showActivity(null);
    }
  }

  /// Marks [activity] as running, on the loaded state too.
  void _showActivity(GitActivity? activity) {
    _activity = activity;
    final current = ref.mounted ? state.value : null;
    if (current != null) state = AsyncData(current.withActivity(activity));
  }

  /// Runs the mutating Git [action], then reloads, also the editor's line
  /// counts, whether it succeeded or threw its [GitException].
  Future<void> _mutate(Future<void> Function(GitWorkTree) action) async {
    try {
      await action(ref.read(gitWorkTreeProvider));
    } finally {
      if (ref.mounted) invalidateGitDiffStats(ref);
      await reload();
    }
  }
}
