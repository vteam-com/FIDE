part of 'core_constants.dart';

/// SharedPreferences keys, so each persisted setting is named in one place.
class PrefKeys {
  /// Which review the Analyzer tab shows: `layout` or `repeated`.
  static const String analyzerReview = 'analyzer_review';

  /// How the Architecture view draws the edges of its folder layers:
  /// `elbows` or `curves`.
  static const String architectureEdgeStyle = 'architecture_edge_style';

  /// How the Architecture view arranges the files: `topDown`,
  /// `leftToRight` or `folders`.
  static const String architectureOrientation = 'architecture_orientation';

  /// Which view the Folder tab shows: `tree` or `layers`.
  static const String folderView = 'folder_view';

  /// Which view the Strings tab shows: `localization` or `spelling`.
  static const String stringsView = 'strings_view';

  /// Which view the Test tab shows: `quality`, `tests` or `coverage`.
  static const String testView = 'test_view';

  /// Which view the Run & Debug tab shows: `launch` or `debug`.
  static const String runView = 'run_view';

  /// Which view the bottom panel shows: `terminal` or `output`.
  static const String bottomView = 'bottom_view';

  /// Local model the AI panel answers with, as its Ollama tag; a
  /// `LocalModel` name, as earlier versions saved, reads as its tag.
  static const String localModel = 'local_model';

  /// Absolute path of the file last opened in the editor.
  static const String lastOpenedFile = 'last_opened_file';

  /// Whether the editor shows Markdown files rendered rather than as text.
  static const String markdownPreview = 'markdown_preview';

  /// Recently opened project folders, newest first.
  static const String mruFolders = 'mru_folders';

  /// Which previews the Preview panel lists: `file` or `project`.
  static const String previewScope = 'preview_scope';

  /// Prefix for a project's cached Info panel metrics; the project path follows.
  static const String projectMetricsPrefix = 'project_metrics_';

  /// Prefix for the files a project showed last in the editor, the most
  /// recent first; the project path follows.
  static const String recentFilesPrefix = 'recent_files_';

  /// Prefix for a project's breakpoints, the lines the debugger pauses
  /// at by file; the project path follows.
  static const String breakpointsPrefix = 'breakpoints_';

  /// Prefix for a project's watch expressions, which the debugger
  /// evaluates where it pauses; the project path follows.
  static const String watchExpressionsPrefix = 'watch_expressions_';

  /// Target platform last chosen in the Execute panel.
  static const String selectedPlatform = 'selected_platform';

  /// Prefix for how long a project's panel actions last took to succeed,
  /// their expected durations; the project path follows.
  static const String taskDurationsPrefix = 'task_durations_';

  /// Theme mode name: `light`, `dark` or `system`.
  static const String themeMode = 'theme_mode';

  /// Zoom of the whole UI, `1` for actual size.
  static const String zoom = 'zoom';
}
