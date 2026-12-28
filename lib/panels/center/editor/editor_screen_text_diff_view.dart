import 'dart:async';

import 'package:fide/models/text_edit.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/staged_changes_provider.dart';
import 'package:fide/widget_services/project_git_actions.dart';
import 'package:fide/widgets/side_by_side_diff.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The side-by-side diff of a text file against its last commit, each of
/// its changes staged, unstaged or discarded at a click.
class EditorScreenTextDiffView extends ConsumerStatefulWidget {
  /// Creates the diff of the file at the absolute [filePath], from
  /// [oldText], its committed text, to [newText], the editor's.
  const EditorScreenTextDiffView({
    super.key,
    required this.filePath,
    required this.oldText,
    required this.newText,
    required this.onDiscardChange,
  });

  /// The file whose changes are shown.
  final String filePath;

  /// The editor's text.
  final String newText;

  /// The committed text.
  final String oldText;

  /// Applies the edit of [newText] discarding a change.
  final ValueChanged<TextEdit> onDiscardChange;

  @override
  ConsumerState<EditorScreenTextDiffView> createState() =>
      _EditorScreenTextDiffViewState();
}

class _EditorScreenTextDiffViewState
    extends ConsumerState<EditorScreenTextDiffView> {
  /// Whether a change is being staged, each text to stage being made from
  /// the one staged before.
  bool _isStaging = false;

  @override
  Widget build(BuildContext context) {
    final staged = ref.watch(stagedChangesProvider(_shown));
    return SideBySideDiff(
      oldText: widget.oldText,
      newText: widget.newText,
      onDiscardChange: widget.onDiscardChange,
      staged: staged.value,
      onStageChange: _stage,
    );
  }

  /// The diff shown, what is staged of which is read.
  ShownDiff get _shown => (
    filePath: widget.filePath,
    committed: widget.oldText,
    modified: widget.newText,
  );

  /// Stages [text] as the file's, a change more of it when [isStaging],
  /// or one less; ignored while what is staged is being read
  /// again, as [text] then misses the change staged last.
  void _stage(String text, {required bool isStaging}) {
    final projectPath = ref.read(currentProjectPathProvider);
    if (_isStaging ||
        projectPath == null ||
        ref.read(stagedChangesProvider(_shown)).isLoading) {
      return;
    }
    _isStaging = true;
    unawaited(
      runGitAction(
        context,
        () => ref
            .read(gitRepoControllerProvider(projectPath).notifier)
            .stageContent(widget.filePath, text),
        isStaging ? GitMessages.stageChange : GitMessages.unstageChange,
      ).whenComplete(() => _isStaging = false),
    );
  }
}
