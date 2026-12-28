import 'package:fide/constants/app_strings.dart';
import 'package:fide/panels/center/editor/editor_screen_audio_view.dart';
import 'package:fide/panels/center/editor/editor_screen_font_view.dart';
import 'package:fide/panels/center/editor/editor_screen_image_diff_view.dart';
import 'package:fide/panels/center/editor/editor_screen_image_view.dart';
import 'package:fide/panels/center/editor/editor_screen_markdown_view.dart';
import 'package:fide/panels/center/editor/editor_screen_text_diff_view.dart';
import 'package:fide/panels/center/editor/editor_screen_unsupported_file_view.dart';
import 'package:fide/panels/center/editor/editor_session.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/loading_placeholder.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The editor's body: a loading or empty state while there is no content,
/// else the view the file of [session] calls for, shown as [viewKind]:
/// its diff, its rendered Markdown, its code ([codePane]), or the image,
/// sound or font it holds.
class EditorFileView extends StatelessWidget {
  /// Creates the body showing [session]'s file.
  const EditorFileView({
    super.key,
    required this.session,
    required this.viewKind,
    required this.isLoading,
    required this.showsMarkdown,
    required this.codePane,
    required this.onOpenAsPlainText,
    required this.onMediaSaveChanged,
  });

  /// Builds the code with its find and status bars.
  final WidgetBuilder codePane;

  /// Whether the file is being formatted, showing a loading state.
  final bool isLoading;

  /// Receives what writes the media view's unsaved edits, null while it
  /// has none.
  final ValueChanged<AsyncCallback?> onMediaSaveChanged;

  /// Opens a file of a type the editor doesn't show as plain text.
  final VoidCallback onOpenAsPlainText;

  /// The file loaded, its text and diff.
  final EditorSession session;

  /// Whether a Markdown file shows rendered rather than as its text.
  final bool showsMarkdown;

  /// How the file shows.
  final FileViewKind viewKind;

  @override
  Widget build(BuildContext context) {
    final filePath = session.filePath;
    if (isLoading) return const LoadingPlaceholder();
    if (filePath.isEmpty) {
      return const EmptyState(message: EditorStrings.noFileSelected);
    }
    return switch (viewKind) {
      FileViewKind.unsupported => EditorScreenUnsupportedFileView(
        filePath: filePath,
        onOpenAsPlainText: onOpenAsPlainText,
      ),
      FileViewKind.image =>
        session.showsDiff
            ? EditorScreenImageDiffView(filePath: filePath)
            : EditorScreenImageView(filePath: filePath),
      FileViewKind.audio => EditorScreenAudioView(
        filePath: filePath,
        onSaveChanged: onMediaSaveChanged,
      ),
      FileViewKind.font => EditorScreenFontView(filePath: filePath),
      FileViewKind.code =>
        session.showsDiff
            ? _buildDiff()
            : showsMarkdown
            ? EditorScreenMarkdownView(
                filePath: filePath,
                text: session.code.text,
              )
            : codePane(context),
    };
  }

  /// The file's side-by-side diff against its committed text, each
  /// change discarded at a click into the editor's text, rebuilt as the
  /// session's diff changes.
  Widget _buildDiff() {
    return ListenableBuilder(
      listenable: session,
      builder: (_ /* context */, _ /* child */) {
        final diff = session.diff;
        if (diff == null) {
          return const EmptyState(message: EditorStrings.noDiffDataAvailable);
        }
        return EditorScreenTextDiffView(
          filePath: session.filePath,
          oldText: diff.oldText,
          newText: diff.newText,
          onDiscardChange: session.discardChange,
        );
      },
    );
  }
}
