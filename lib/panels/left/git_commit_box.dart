import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/providers/git_commit_draft_controller.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/providers/left_panel_tab.dart';
import 'package:fide/widget_services/project_git_actions.dart';
import 'package:fide/widgets/app_text_field.dart';
import 'package:fide/widgets/message_box.dart';
import 'package:fide/widgets/optional_tooltip.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:fide/widgets/task_button.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Git tab's commit box: the message of the repository at
/// [projectPath]'s commit, which the AI can write, then Commit and, when
/// the last commit can be, Amend; its draft lives in
/// [gitCommitDraftProvider], so it survives switching tabs.
class GitCommitBox extends ConsumerStatefulWidget {
  /// The project whose repository commits.
  final String projectPath;

  /// Whether a merge conflict remains, which blocks every commit.
  final bool hasConflicts;

  /// Whether the last commit is unpushed, so it can be amended.
  final bool canAmend;

  /// Creates the commit box of the repository at [projectPath].
  const GitCommitBox({
    super.key,
    required this.projectPath,
    required this.hasConflicts,
    required this.canAmend,
  });

  @override
  ConsumerState<GitCommitBox> createState() => _GitCommitBoxState();
}

class _GitCommitBoxState extends ConsumerState<GitCommitBox> {
  /// The field's text, kept in step with the draft both ways.
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(gitCommitDraftProvider(widget.projectPath)).message,
    )..addListener(_recordEdit);
  }

  /// The draft the box shows and acts on.
  GitCommitDraftController get _draft =>
      ref.read(gitCommitDraftProvider(widget.projectPath).notifier);

  /// Records the text typed in the draft.
  void _recordEdit() => _draft.edit(_controller.text);

  /// Fills the message with one the AI writes, telling why it failed.
  Future<void> _writeMessage() async {
    try {
      await _draft.writeMessage();
    } on Exception catch (e) {
      if (mounted) {
        MessageBox.showError(
          context,
          '${AppStrings.aiCommitMessageFailed}${ReadableError.describe(e)}',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(gitCommitDraftProvider(widget.projectPath));
    // The AI's message, or a commit clearing it, shows in the field
    ref.listen(
      gitCommitDraftProvider(widget.projectPath).select((d) => d.message),
      (_, message) {
        if (_controller.text != message) _controller.text = message;
      },
    );
    final writing = draft.isWritingMessage;
    final blocked = writing || widget.hasConflicts;
    // Commit needs a message: without one there is nothing to report
    final canCommit = !blocked && !draft.isCommitting && draft.hasMessage;
    return Column(
      spacing: AppSpacing.medium,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape):
                _draft.stopWritingMessage,
          },
          child: AppTextField(
            controller: _controller,
            hintText: writing
                ? AppStrings.commitMessageWritingHint
                : AppStrings.commitMessageHint,
            maxLines: AppMetric.aiInputMaxLines,
            readOnly: writing || draft.isCommitting,
            trailing: TaskButton(
              icon: AppIcon.ai,
              tooltip: AppStrings.writeCommitMessage,
              running: writing,
              onRun: _writeMessage,
              onStop: _draft.stopWritingMessage,
            ),
          ),
        ),
        // A merge conflict left unresolved blocks every commit
        OptionalTooltip(
          message: widget.hasConflicts
              ? AppStrings.resolveConflictsBeforeCommit
              : null,
          child: Row(
            spacing: AppSpacing.medium,
            children: [
              TaskButton(
                icon: LeftPanelTab.git.icon,
                label: AppStrings.commit,
                tooltip: AppStrings.commit,
                prominent: true,
                running: draft.isCommitting,
                onRun: !canCommit
                    ? null
                    : () => runGitAction(
                        context,
                        _draft.commit,
                        GitMessages.commit,
                      ),
              ),
              if (widget.canAmend)
                SecondaryButton(
                  onPressed: blocked || draft.isCommitting
                      ? null
                      : () => runGitAction(
                          context,
                          _draft.amend,
                          GitMessages.amend,
                        ),
                  label: AppStrings.amend,
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
