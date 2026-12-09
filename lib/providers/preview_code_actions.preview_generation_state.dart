part of 'preview_code_actions.dart';

/// Whether [PreviewCodeActions] is generating previews for the Preview
/// panel's file, and the widgets its last generation couldn't preview.
@immutable
class PreviewGenerationState {
  /// Whether previews are being generated for the file's widgets.
  final bool isGenerating;

  /// The widgets the last generation couldn't preview, and why.
  final List<PreviewSkip> skipped;

  /// Creates the state.
  const PreviewGenerationState({
    this.isGenerating = false,
    this.skipped = const [],
  });

  /// The widgets of the file scanned as [scan] still without a preview
  /// that the last generation couldn't preview, and why.
  List<PreviewSkip> unpreviewableIn(PreviewScan scan) {
    final missing = {
      for (final widget in scan.widgetsWithoutPreview) widget.name,
    };
    return [
      for (final skip in skipped)
        if (missing.contains(skip.widget)) skip,
    ];
  }

  /// A copy with the given fields replaced.
  PreviewGenerationState copyWith({
    bool? isGenerating,
    List<PreviewSkip>? skipped,
  }) {
    return PreviewGenerationState(
      isGenerating: isGenerating ?? this.isGenerating,
      skipped: skipped ?? this.skipped,
    );
  }
}
