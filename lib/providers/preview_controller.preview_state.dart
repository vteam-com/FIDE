part of 'preview_controller.dart';

/// What the Preview panel shows about the file selected.
enum PreviewStatus {
  /// No Dart file is selected.
  noFile,

  /// The file is a `part of` a library FIDE can't find.
  part,

  /// The file has no preview.
  noPreviews,

  /// The preview host is starting, compiling the project.
  starting,

  /// The previews are reloading after a change.
  reloading,

  /// The previews are live.
  ready,

  /// The previews failed to compile or the host stopped; see
  /// [PreviewState.message].
  failed,
}

/// A preview of the project's list: its file and its declaration's label.
typedef PreviewKey = ({String path, String label});

/// The Preview panel's file, its previews and their latest frames.
@immutable
class PreviewState {
  /// The file shown, absolute; null when none is selected.
  final String? filePath;

  /// The library whose previews show for [filePath], a part of it,
  /// absolute; null when [filePath] is no part.
  final String? libraryPath;

  /// What the panel shows.
  final PreviewStatus status;

  /// The file's previews and widgets.
  final PreviewScan scan;

  /// The previews the host renders, with their latest frames.
  final List<PreviewItem> items;

  /// The host's list [items] come from; frames of another are dropped.
  final int generation;

  /// Why the previews failed, with the compile errors; empty otherwise, or
  /// once cleared.
  final String message;

  /// The latest errors the previews reported while running.
  final List<String> logs;

  /// The brightness the previews render in: [ThemeMode.system] for each
  /// preview's own, else FIDE's.
  final ThemeMode brightness;

  /// Whether previews are being generated for the file's widgets.
  final bool isGenerating;

  /// The widgets the last generation couldn't preview, and why.
  final List<PreviewSkip> skipped;

  /// Which previews the panel lists.
  final PreviewScope scope;

  /// The project's files with previews, for [PreviewScope.project].
  final List<PreviewFileScan> projectFiles;

  /// The one project preview expanded and rendered; null when all are
  /// collapsed.
  final PreviewKey? expanded;

  /// Whether the project is being scanned for its previews.
  final bool isScanning;

  /// Creates the state.
  const PreviewState({
    this.filePath,
    this.libraryPath,
    this.status = PreviewStatus.noFile,
    this.scan = PreviewScan.empty,
    this.items = const [],
    this.generation = 0,
    this.message = '',
    this.logs = const [],
    this.brightness = ThemeMode.system,
    this.isGenerating = false,
    this.skipped = const [],
    this.scope = PreviewScope.file,
    this.projectFiles = const [],
    this.expanded,
    this.isScanning = false,
  });

  /// The widgets of the file still without a preview that the last
  /// generation couldn't preview, and why.
  List<PreviewSkip> get unpreviewable {
    final missing = {
      for (final widget in scan.widgetsWithoutPreview) widget.name,
    };
    return [
      for (final skip in skipped)
        if (missing.contains(skip.widget)) skip,
    ];
  }

  /// The file whose previews show: [libraryPath] for a part, else
  /// [filePath].
  String? get previewPath => libraryPath ?? filePath;

  /// Whether the host is busy starting or reloading.
  bool get isBusy =>
      isScanning ||
      status == PreviewStatus.starting ||
      status == PreviewStatus.reloading;

  /// A copy with the given fields replaced.
  PreviewState copyWith({
    String? filePath,
    ({String? path})? libraryPath,
    PreviewStatus? status,
    PreviewScan? scan,
    List<PreviewItem>? items,
    int? generation,
    String? message,
    List<String>? logs,
    ThemeMode? brightness,
    bool? isGenerating,
    List<PreviewSkip>? skipped,
    PreviewScope? scope,
    List<PreviewFileScan>? projectFiles,
    ({PreviewKey? key})? expanded,
    bool? isScanning,
  }) {
    return PreviewState(
      filePath: filePath ?? this.filePath,
      libraryPath: libraryPath == null ? this.libraryPath : libraryPath.path,
      status: status ?? this.status,
      scan: scan ?? this.scan,
      items: items ?? this.items,
      generation: generation ?? this.generation,
      message: message ?? this.message,
      logs: logs ?? this.logs,
      brightness: brightness ?? this.brightness,
      isGenerating: isGenerating ?? this.isGenerating,
      skipped: skipped ?? this.skipped,
      scope: scope ?? this.scope,
      projectFiles: projectFiles ?? this.projectFiles,
      expanded: expanded == null ? this.expanded : expanded.key,
      isScanning: isScanning ?? this.isScanning,
    );
  }
}
