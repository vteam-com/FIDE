import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/file_changed_exception.dart';
import 'package:fide/models/preview_frame.dart';
import 'package:fide/models/preview_item.dart';
import 'package:fide/models/preview_scan.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/preview_controller.dart';
import 'package:fide/providers/preview_service_providers.dart';
import 'package:fide/providers/project_editor.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/preview_generator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'preview_code_actions.preview_generation_state.dart';

/// The code actions of the Preview panel, kept for the open project, so
/// the Preview tab rings while previews are written, panel open or not.
final previewCodeActionsProvider =
    NotifierProvider<PreviewCodeActions, PreviewGenerationState>(
      PreviewCodeActions.new,
    );

/// Writes the Preview panel's changes to the project's code: previews
/// generated for the widgets of the file shown, and a preview's size set
/// in its annotation. The saved file then reloads the previews, through
/// [PreviewController].
class PreviewCodeActions extends Notifier<PreviewGenerationState> {
  @override
  PreviewGenerationState build() {
    // A new project starts with nothing generated
    ref.watch(currentProjectPathProvider);
    // Another file shown forgets what the last generation skipped
    ref.listen(
      previewControllerProvider.select((preview) => preview.filePath),
      (_, _) => state = state.copyWith(skipped: const []),
    );
    return const PreviewGenerationState();
  }

  /// Adds a preview to the file shown for each widget that has none, by
  /// code alone (see [PreviewGenerator]); the saved file then reloads the
  /// previews, and the widgets it couldn't preview show why. Returns what
  /// was generated.
  Future<PreviewGeneration?> generatePreviews() async {
    final path = _previewPath;
    final project = ref.read(currentProjectPathProvider);
    if (path == null || project == null) return null;
    state = state.copyWith(isGenerating: true, skipped: const []);
    PreviewGeneration? generation;
    try {
      // Generated from the editor's text, which the edit saves first
      final content =
          ref.read(openDocumentsProvider).contentOf(path) ??
          await ref.read(fileContentReaderProvider).readToEdit(path);
      final result = generation = await ref
          .read(previewGeneratorProvider)
          .generateFile(projectPath: project, path: path, content: content);
      if (result.added.isNotEmpty) {
        // Written only over the content it was generated from
        await _editFile(path, (current) {
          if (current != content) {
            throw const FileChangedException(EditorStrings.previewFileChanged);
          }
          return result.content;
        });
      }
      if (ref.mounted && _previewPath == path) {
        state = state.copyWith(skipped: result.skipped);
      }
    } finally {
      if (ref.mounted) state = state.copyWith(isGenerating: false);
    }
    return generation;
  }

  /// Writes the size [item] renders at, as its latest [frame] shows, in its
  /// annotation in [path]: its width and height fixed, or Auto, as the
  /// user set them; the saved file then reloads the previews.
  Future<void> fixSize(
    String path,
    PreviewItem item,
    PreviewFrame frame,
  ) async {
    final fixer = ref.read(previewSizeFixerProvider);
    await _editFile(
      path,
      (content) => fixer.withSize(
        content,
        label: item.function,
        annotation: item.annotation,
        width: frame.fixedWidth,
        height: frame.fixedHeight,
      ),
    );
  }

  /// The file whose previews the Preview panel shows.
  String? get _previewPath => ref.read(previewControllerProvider).previewPath;

  /// Rewrites [path] with what [edit] makes of its content, formatted,
  /// through the editor's project-wide edits; nothing when [edit] returns
  /// null.
  Future<void> _editFile(
    String path,
    String? Function(String content) edit,
  ) async {
    await ref
        .read(projectEditorProvider)
        .applyFileEdit(path, edit, formatter: ref.read(codeFormatterProvider));
  }
}
