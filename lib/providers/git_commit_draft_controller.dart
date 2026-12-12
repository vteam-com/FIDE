import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/git_commit_draft.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/providers/keep_while_open.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/git_runner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The commit message drafted for the repository at a project path, and
/// the AI writing it or the commit using it, kept while other tabs show
/// and dropped once another project opens,
/// so what the user typed and the work it started survive switching tabs.
final gitCommitDraftProvider = NotifierProvider.autoDispose
    .family<GitCommitDraftController, GitCommitDraft, String>(
      GitCommitDraftController.new,
    );

/// Holds a repository's [GitCommitDraft] and runs what it starts: the AI
/// writing the message, the commit and the amend.
class GitCommitDraftController extends Notifier<GitCommitDraft> {
  /// Creates the draft of the repository at [projectPath].
  GitCommitDraftController(this.projectPath);

  /// Folder of the repository.
  final String projectPath;

  /// Stops the AI writing the message; null while it isn't.
  AiCancelToken? _messageCancel;

  /// The repository the draft commits to.
  GitRepoController get _repo =>
      ref.read(gitRepoControllerProvider(projectPath).notifier);

  @override
  GitCommitDraft build() {
    keepWhileOpen(ref, projectPath);
    ref.onDispose(stopWritingMessage);
    return const GitCommitDraft();
  }

  /// Records [message] as typed.
  void edit(String message) {
    if (message != state.message) state = state.copyWith(message: message);
  }

  /// Fills the message with one the AI writes from the staged changes,
  /// until [stopWritingMessage]; a stopped one leaves the message as it
  /// was. Rethrows what else stops it, for the panel to tell.
  Future<void> writeMessage() async {
    if (_messageCancel != null) return;
    final cancel = _messageCancel = AiCancelToken();
    state = state.copyWith(isWritingMessage: true);
    try {
      final message = await _repo.writeCommitMessage(cancel);
      if (ref.mounted && message.isNotEmpty) {
        state = state.copyWith(message: message);
      }
    } on AiCancelledException {
      // Stopped by the user: the message stays as it was
    } finally {
      _messageCancel = null;
      if (ref.mounted) state = state.copyWith(isWritingMessage: false);
    }
  }

  /// Stops the AI writing the message.
  void stopWritingMessage() => _messageCancel?.cancel();

  /// Commits the staged changes with the message; without one, fails as
  /// Git would, so no caller reports a commit that didn't happen.
  Future<void> commit() async {
    if (!state.hasMessage) {
      throw const GitException(
        '${DataKeys.git} ${DataKeys.commit}',
        AppStrings.commitMessageMissing,
      );
    }
    await _runCommit((repo, message) => repo.commit(message));
  }

  /// Amends the last commit with the staged changes, rewording it when a
  /// message was entered.
  Future<void> amend() => _runCommit((repo, message) => repo.amend(message));

  /// Runs a commit-like [action] with the message, marking the draft
  /// committing while it runs and clearing the message once it succeeds;
  /// a failure keeps the message as typed and is rethrown.
  Future<void> _runCommit(
    Future<void> Function(GitRepoController repo, String message) action,
  ) async {
    final message = state.message;
    state = state.copyWith(isCommitting: true);
    var committed = false;
    try {
      await action(_repo, message);
      committed = true;
    } finally {
      if (ref.mounted) {
        state = committed
            ? const GitCommitDraft()
            : state.copyWith(isCommitting: false);
      }
    }
  }
}
