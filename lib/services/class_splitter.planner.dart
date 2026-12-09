part of 'class_splitter.dart';

/// Plans a [ClassSplitter] run over an overlay of the project, so every
/// step re-resolves the files as already changed, without touching disk:
/// runs its steps ([_StateGatherer], [_StateTestCleaning], [_Privatizer],
/// [_ClassMover]), which fill one [_SplitPlan], then checks the plan.
class _Planner {
  _Planner({
    required String sdkPath,
    required String projectPath,
    required String filePath,
    required String Function(String path) readFile,
    required this._statesOnly,
  }) : _plan = _SplitPlan(
         sdkPath: sdkPath,
         projectPath: projectPath,
         filePath: filePath,
         readFile: readFile,
       );

  /// The scheme of a package library's URI.
  static const String _packageScheme = 'package';

  /// Whether only the widgets' `State`s are tidied, no class split off;
  /// see [ClassSplitter.plan].
  final bool _statesOnly;

  /// What the steps planned so far.
  final _SplitPlan _plan;

  /// Moves each widget's `State` beside it, from the part file holding
  /// it, removes, when [_statesOnly], every reach into it from the tests,
  /// and makes it private, unless another library uses it; then,
  /// unless [_statesOnly], splits the file until one public class is
  /// left besides such `State`s, each staying with its widget; then checks
  /// that no changed file gained compile errors.
  Future<ClassSplitResult> run() async {
    final filePath = _plan.filePath;
    // Unresolved code (stale packages, broken imports) can't be split safely
    final existing = await _plan.analysis.errorsIn(filePath);
    if (existing.isNotEmpty) {
      throw ClassSplitException(
        '${p.basename(filePath)} has '
        '${existing.length.count('compile error')}; '
        'fix them, or run `flutter pub get`, and try again:\n'
        '${existing.first}',
      );
    }
    await _StateGatherer(_plan).gather();
    if (_statesOnly) await _StateTestCleaning(_plan).clean();
    final privatizer = _Privatizer(_plan);
    final mover = _ClassMover(_plan);
    // Public States other libraries use, which stay public by their
    // widget; tests reaching into one are flagged by the Widget States
    // check, as making it private would break them
    final settled = <String>{};
    while (true) {
      final library = await _plan.libraryContaining(filePath);
      final unit = _SplitPlan.unitAt(library, filePath);
      final classes = unit.unit.declarations
          .whereType<ClassDeclaration>()
          .where((c) => !Identifier.isPrivateName(c.namePart.typeName.lexeme))
          .toList();
      final states = classes
          .where((c) => WidgetStates.isState(c.declaredFragment!.element))
          .toList();
      final tidied = [
        for (final state in states)
          if (!_SplitPlan.isLeftAlone(unit, state)) state,
      ];
      final state = await privatizer.nextPrivatizable(library, tidied, settled);
      if (state != null) {
        await privatizer.privatize(library, state);
        continue;
      }
      final splittable = classes.where((c) => !states.contains(c)).toList();
      if (_statesOnly || splittable.length <= 1) break;

      final stem = p.basenameWithoutExtension(filePath);
      final keep = splittable.firstWhere(
        (c) => _ClassMover.fileStemFor(c) == stem,
        orElse: () => splittable.first,
      );
      final moving = splittable.firstWhere((c) => c != keep);
      _ClassMover.checkNoSharedState(moving, states);
      await mover.move(library, unit, moving);
    }
    if (_plan.changed.isEmpty) {
      throw ClassSplitException(
        _statesOnly
            ? 'Its widgets\' States are beside them already, and private '
                  'unless other files use them'
            : 'The file already has one public class',
      );
    }
    await _checkErrors();
    await _checkLayers();
    return _plan.result;
  }

  /// Throws when a changed file has more compile errors than before.
  Future<void> _checkErrors() async {
    await _plan.analysis.applyChanges();
    await _plan.analysis.checkNoNewErrors(
      _plan.changed.keys,
      _plan.baselineErrors,
      action: AppStrings.splitting,
      failure: ClassSplitException.new,
    );
  }

  /// Throws when the changed files add a Layers issue fCheck would report
  /// for `lib`, such as files or folders depending on each other.
  Future<void> _checkLayers() async {
    final projectPath = _plan.projectPath;
    final lib = p.join(projectPath, ProjectPaths.libFolder);
    final relative = ProjectPaths(projectPath).relativeOf;
    final package = (await _plan.libraryContaining(_plan.filePath)).element.uri;
    final packageName = package.isScheme(_packageScheme)
        ? package.pathSegments.first
        : null;
    final before = ImportGraph.parse({
      // The files as they are, without those the split creates
      for (final path in _plan.dartFiles)
        if (p.isWithin(lib, path) && !_plan.created.contains(path))
          relative(path): _plan.onDiskText(path),
    }, packageName: packageName);
    final after = before.updated({
      for (final MapEntry(key: path, value: content) in _plan.changed.entries)
        if (p.isWithin(lib, path)) relative(path): content,
    }, packageName: packageName);
    final added = ImportGraph.compareIssues(
      before.layerIssues,
      after.layerIssues,
    ).added;
    if (added.isNotEmpty) {
      throw ClassSplitException(
        'Splitting would add a Layers issue fCheck reports: '
        '${added.first.message}',
      );
    }
  }
}
