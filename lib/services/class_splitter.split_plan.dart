part of 'class_splitter.dart';

/// What a [ClassSplitter] run plans, filled in by each of its steps
/// (gathering `State`s, cleaning tests, privatizing, moving classes), over
/// an overlay of the project, so every step re-resolves the files as
/// already changed, without touching disk.
class _SplitPlan {
  /// Creates the plan of splitting [filePath], in the project at
  /// [projectPath], resolved against the Dart SDK at [sdkPath], reading
  /// files through [_readFile].
  _SplitPlan({
    required String sdkPath,
    required this.projectPath,
    required this.filePath,
    required this._readFile,
  }) : analysis = OverlayAnalysis(projectPath: projectPath, sdkPath: sdkPath);

  /// The file being split.
  final String filePath;

  /// The project's folder.
  final String projectPath;

  /// Reads a file's text from disk; see [ClassSplitter.readFile].
  final String Function(String path) _readFile;

  /// Text of each project file read from disk so far, each read once.
  final Map<String, String> _onDisk = {};

  /// The project's Dart files on disk, listed once, on first use.
  late final List<String> dartFiles = [
    for (final path in _context.contextRoot.analyzedFiles())
      if (FileTypeUtils.isDartFile(path)) path,
  ];

  /// The project's analysis, with the planned files overlaid.
  final OverlayAnalysis analysis;

  /// The context analyzing the file being split.
  late final AnalysisContext _context = analysis.collection.contextFor(
    filePath,
  );

  /// Planned content of every changed file.
  final Map<String, String> changed = {};

  /// Files created by the plan, in split order.
  final List<String> created = [];

  /// The widget `State`s the plan made private, by their public name.
  final List<String> privatized = [];

  /// The widget `State`s the plan moved beside their widget, by name.
  final List<String> gathered = [];

  /// The part files the plan emptied, to delete, each by the file that
  /// took in what it held.
  final Map<String, String> merged = {};

  /// How many statements reaching into a widget's `State` the plan removed
  /// from each test file, by path.
  final Map<String, int> cleanedTests = {};

  /// The methods the plan moved out of each widget `State`, which tests
  /// called, by the `State`'s name.
  final Map<String, List<String>> movedOut = {};

  /// Compile errors of each changed file before the plan touched it; new
  /// files start at zero.
  final Map<String, int> baselineErrors = {};

  /// The plan as a result.
  ClassSplitResult get result => ClassSplitResult(
    files: Map.of(changed),
    createdFiles: created,
    privatizedStates: privatized,
    gatheredStates: gathered,
    mergedFiles: merged,
    cleanedTests: cleanedTests,
    movedOutOfStates: movedOut,
  );

  /// Records [path]'s compile errors as they are before the plan first
  /// changes it.
  Future<void> recordBaseline(String path) async {
    if (!baselineErrors.containsKey(path)) {
      baselineErrors[path] = (await analysis.errorsIn(path)).length;
    }
  }

  /// [path]'s text on disk, read at most once.
  String onDiskText(String path) =>
      _onDisk.putIfAbsent(path, () => _readFile(path));

  /// [path]'s planned content, else its text on disk, read at most once.
  String textOf(String path) => changed[path] ?? onDiskText(path);

  /// Overlays [content] at [path] for the next analysis.
  void write(String path, String content) {
    changed[path] = content;
    analysis.overlay(path, content);
  }

  /// The resolved library [path] belongs to.
  Future<ResolvedLibraryResult> libraryContaining(String path) async {
    final result = await _context.currentSession.getResolvedLibraryContaining(
      path,
    );
    if (result is! ResolvedLibraryResult) {
      throw ClassSplitException(
        'Couldn\'t analyze ${p.basename(path)}; run `flutter pub get` first',
      );
    }
    return result;
  }

  /// The unit of [library] stored at [path].
  static ResolvedUnitResult unitAt(
    ResolvedLibraryResult library,
    String path,
  ) => library.units.firstWhere((unit) => unit.path == path);

  /// Whether [state], a widget's `State` in [unit], is left as it is by
  /// an `// ignore: fcheck_widget_state` comment, as the Widget States
  /// check leaves it: one ending its line, or among the comments its file
  /// starts with.
  static bool isLeftAlone(ResolvedUnitResult unit, ClassDeclaration state) =>
      ParsedSourceFile(
        unit.path,
        unit.content,
        ignoreName: WidgetStates.ignoreName,
      ).isIgnoredAt(state);
}
