part of 'reference_finder.dart';

/// A declaration the outline lists, resolved: its node, element and name.
typedef _Target = ({
  ResolvedUnitResult unit,
  Declaration declaration,
  Element element,
  String name,
});

/// The worker's reply to a [ReferenceRequest]: its [answer], or the
/// [error] message it failed with.
typedef _ReferenceReply = ({Object? answer, String? error});

/// Logs the requests the worker failed to answer.
final Logger _logger = Logger('ReferenceFinder');

/// The [ReferenceFinder] side running in the background isolate: one
/// project analysis answering requests in turn.
///
/// Files are read through an overlay so a rename can be checked against the
/// analysis before anything is written.
class _ReferenceWorker {
  _ReferenceWorker(this._projectPath, this._sdkPath)
    : _analysis = OverlayAnalysis(projectPath: _projectPath, sdkPath: _sdkPath);

  /// A whole Dart identifier.
  static final RegExp _identifier = RegExp('^$identifierPattern\$');

  /// The project's analysis, with a change being checked overlaid; built
  /// again once the project's configuration changes ([_configStamps]).
  OverlayAnalysis _analysis;

  /// The project's analysis contexts.
  AnalysisContextCollection get _collection => _analysis.collection;

  /// The project's files resolved for the project-wide analyses, kept
  /// from one run to the next; never resolved while a change is overlaid.
  late ResolvedUnits _units = ResolvedUnits(_collection);

  /// The analyzed Dart files, with their modification times and text.
  FileTexts _files = FileTexts();

  /// Whether a refresh has run: the files it finds after the first are
  /// new to the analysis, which may have seen them missing.
  bool _refreshed = false;

  /// The Dart SDK the project is resolved against.
  final String _sdkPath;

  /// The modification times of the project's configuration files (its
  /// pubspec, analysis options and package config) at the last refresh,
  /// `null` for one missing; null before the first: a context reads them
  /// only when built, so a change builds the analysis again.
  String? _configStamps;

  /// The analyzed project's folder: what it calls elsewhere isn't listed.
  final String _projectPath;

  /// Answers the requests in turn, skipping one a newer request of its
  /// kind replaced while it waited (see [ReferenceRequest.isLatestOnly]).
  final SupersedingJobs _requests = SupersedingJobs();

  /// Isolate entry: sends a request port through `args.$1`, then answers
  /// each `(request, replyPort)` with a [_ReferenceReply] holding the
  /// [ReferenceRequest]'s answer, or the error message instead; a request
  /// a newer one of its kind replaced while it waited answers
  /// [ReferenceFinder.superseded] (see [ReferenceRequest.isLatestOnly]).
  static void main((SendPort, String, String) args) {
    final (ready, projectPath, sdkPath) = args;
    final worker = _ReferenceWorker(projectPath, sdkPath);
    final requests = ReceivePort();
    ready.send(requests.sendPort);
    requests.listen((message) {
      final (request, reply) = message as (ReferenceRequest<Object?>, SendPort);
      worker._requests.add(
        () async {
          await worker._refresh();
          reply.send((answer: await worker._answer(request), error: null));
        },
        kind: request.isLatestOnly ? request.runtimeType : null,
        isAlive: () => true,
        // Whatever a request throws, an analysis error as well as the
        // StateError naming what it can't find, is its answer: the
        // caller waits for one, across the isolate's boundary
        onError: (error) {
          _logger.fine('Reference request failed: $error');
          reply.send((answer: null, error: ReadableError.describe(error)));
        },
        onSuperseded: () =>
            reply.send((answer: null, error: ReferenceFinder.superseded)),
      );
    });
  }

  /// The answer to [request].
  Future<Object?> _answer(ReferenceRequest<Object?> request) async =>
      switch (request) {
        FindReferencesRequest(:final filePath, :final line, :final column) =>
          await _find(await _targetAt(filePath, line, column)),
        CalleesRequest(:final filePath, :final line, :final column) => _callees(
          await _targetAt(filePath, line, column),
        ),
        DefinitionRequest(:final filePath, :final offset, :final content) =>
          await _definition(filePath, offset, content),
        RenameRequest(
          :final filePath,
          :final line,
          :final column,
          :final newName,
        ) =>
          await _rename(await _targetAt(filePath, line, column), newName),
        RenameAtCaretRequest(:final filePath, :final offset, :final newName) =>
          await _rename(await _targetAtCaret(filePath, offset), newName),
        LookupFieldRequest(:final filePath, :final offset) =>
          await _lookupField(filePath, offset, {}),
        LookupFieldsRequest(:final sites) => await _lookupFields(sites),
        CheckCompilesRequest(:final contents, :final action) =>
          await _checkCompiles(contents, action).then((_) => null),
        final ResolvedAnalysisRequest<Object?> analysis => await analysis.runOn(
          _units,
        ),
      };

  /// See [ReferenceFinder.find].
  Future<List<SearchResult>> _find(_Target target) async {
    final uses = await _usesOf(target, renaming: false);
    return [
      for (final fileUses in uses.values)
        for (final use in fileUses.uses) use.result,
    ]..sort(
      (a, b) => a.location.path != b.location.path
          ? a.location.path.compareTo(b.location.path)
          : a.location.line != b.location.line
          ? a.location.line.compareTo(b.location.line)
          : a.matchStart.compareTo(b.matchStart),
    );
  }

  /// See [ReferenceFinder.callees].
  List<SearchResult> _callees(_Target target) => [
    for (final callee in _CalleeVisitor.calleesOf(target.declaration))
      if (!NameUses.same(callee, target.element)) ?_declarationOf(callee),
  ];

  /// See [ReferenceFinder.definition].
  Future<SearchResult> _definition(
    String filePath,
    int offset,
    String content,
  ) async {
    if (!p.isWithin(_projectPath, filePath)) {
      throw StateError('${p.basename(filePath)} isn\'t in the project');
    }
    // Unsaved edits are analyzed as the file, so the offset lands on them
    final edited = content == _analysis.read(filePath)
        ? const <String, String>{}
        : {filePath: content};
    return _overlaid(edited, () async {
      final unit = await _resolvedUnit(filePath);
      if (unit == null) throw StateError(AppStrings.cantAnalyze(filePath));
      final element = NameLocator.elementAt(unit.unit, offset);
      if (element == null) throw StateError('No name to go to at the caret');
      final place = _declarationOf(element);
      if (place != null) return place;
      final library = element.library?.uri;
      throw StateError(
        '${element.displayName} is declared outside the project'
        '${library == null ? '' : ', in $library'}',
      );
    });
  }

  /// Where [element] is declared, as a place in the code naming it (its
  /// class for an implicit constructor, its field for an implicit getter
  /// or setter); null when the project doesn't declare it.
  SearchResult? _declarationOf(Element element) {
    final declared = _declaredOf(element);
    final fragment = declared.firstFragment;
    final library = fragment.libraryFragment;
    final path = library?.source.fullName;
    if (library == null || path == null || !p.isWithin(_projectPath, path)) {
      return null;
    }
    final nameOffset = fragment.nameOffset;
    return NameUses.resultAt(
      path,
      _analysis.read(path),
      library.lineInfo,
      nameOffset ?? fragment.offset,
      // An unnamed constructor's place has no name to mark
      nameOffset == null ? 0 : declared.name?.length ?? 0,
    );
  }

  /// What declares [element] in the code: its class for an implicit
  /// constructor, its field for an implicit getter or setter, else itself.
  static Element _declaredOf(Element element) => switch (element) {
    ConstructorElement(isOriginDeclaration: false, :final enclosingElement) =>
      enclosingElement,
    PropertyAccessorElement(isOriginDeclaration: false, :final variable) =>
      variable,
    _ => element,
  };

  /// The outline declaration of the name at the caret [offset] of
  /// [filePath]: the one it declares or refers to; throws when there is no
  /// name there, or the project doesn't declare it as an outline entry.
  Future<_Target> _targetAtCaret(String filePath, int offset) async {
    final unit = await _resolvedUnit(filePath);
    if (unit == null) throw StateError(AppStrings.cantAnalyze(filePath));
    final element = NameLocator.elementAt(unit.unit, offset);
    if (element == null) throw StateError('No name to rename at the caret');
    final declared = _declaredOf(element);
    final path = declared.firstFragment.libraryFragment?.source.fullName;
    final declaringUnit = path == null || !p.isWithin(_projectPath, path)
        ? null
        : await _resolvedUnit(path);
    final declaration = declaringUnit == null
        ? null
        : _declarationNodeOf(declaringUnit.unit, declared);
    final name = declared.name;
    if (declaringUnit == null || declaration == null || name == null) {
      throw StateError(
        '${element.displayName} isn\'t declared in the project as a class, '
        'function, method or variable',
      );
    }
    return (
      unit: declaringUnit,
      declaration: declaration,
      element: declared,
      name: name,
    );
  }

  /// The class, function, method or variable of [unit] declaring
  /// [element]; null when none does.
  static Declaration? _declarationNodeOf(
    CompilationUnit unit,
    Element element,
  ) {
    Declaration? found;
    void visit(AstNode node) {
      if (found != null) return;
      if (node case final Declaration declaration
          when node is ClassDeclaration ||
              node is FunctionDeclaration ||
              node is MethodDeclaration ||
              node is VariableDeclaration) {
        final declared = declaration.declaredFragment?.element;
        if (declared != null && NameUses.same(declared, element)) {
          found = declaration;
          return;
        }
      }
      node.childEntities.whereType<AstNode>().forEach(visit);
    }

    visit(unit);
    return found;
  }

  /// See [ReferenceFinder.rename].
  Future<Map<String, String>> _rename(_Target target, String newName) async {
    if (!_identifier.hasMatch(newName)) {
      throw ArgumentError('"$newName" isn\'t a valid Dart name');
    }
    if (newName == target.name) return const {};

    // Every use, plus the declaration's own name
    final offsets = {
      for (final MapEntry(key: path, value: fileUses) in (await _usesOf(
        target,
        renaming: true,
      )).entries)
        path: (
          content: fileUses.content,
          offsets: {for (final use in fileUses.uses) use.offset},
        ),
    };
    final declared = target.unit.path;
    offsets.putIfAbsent(
      declared,
      () => (content: target.unit.content, offsets: <int>{}),
    );
    offsets[declared]!.offsets.add(_nameOffset(target.declaration));

    final renamed = {
      for (final MapEntry(key: path, value: file) in offsets.entries)
        path: _replaced(
          file.content,
          file.offsets,
          target.name.length,
          newName,
        ),
    };
    await _checkCompiles(renamed, 'Renaming');
    return renamed;
  }

  /// [content] with the [length] characters at each of [offsets] replaced
  /// by [replacement].
  static String _replaced(
    String content,
    Set<int> offsets,
    int length,
    String replacement,
  ) {
    return TextEdit.applyAll(content, [
      for (final offset in offsets) TextEdit(offset, length, replacement),
    ]);
  }

  /// Where [declaration]'s name starts.
  static int _nameOffset(Declaration declaration) => switch (declaration) {
    ClassDeclaration(:final namePart) => namePart.typeName.offset,
    FunctionDeclaration(:final name) => name.offset,
    MethodDeclaration(:final name) => name.offset,
    VariableDeclaration(:final name) => name.offset,
    _ => throw StateError('Can\'t rename a ${declaration.runtimeType}'),
  };

  /// Throws, leaving the analysis as it was, when [contents] would give any
  /// of their files more compile errors than it has now; [action] names
  /// the change in the message.
  Future<void> _checkCompiles(
    Map<String, String> contents,
    String action,
  ) async {
    final before = await _analysis.errorCounts(contents.keys);
    await _overlaid(
      contents,
      () => _analysis.checkNoNewErrors(contents.keys, before, action: action),
    );
  }

  /// What [body] answers with [contents] analyzed as their files' text;
  /// the files on disk are analyzed again afterwards, even when it throws.
  Future<T> _overlaid<T>(
    Map<String, String> contents,
    Future<T> Function() body,
  ) async {
    try {
      contents.forEach(_analysis.overlay);
      await _analysis.applyChanges();
      return await body();
    } finally {
      contents.keys.forEach(_analysis.removeOverlay);
      await _analysis.applyChanges();
    }
  }

  /// The outline declaration starting at 1-based [line] and [column] of
  /// [filePath]; throws when there is none (e.g. unsaved edits moved it),
  /// since no count beats a wrong zero.
  Future<_Target> _targetAt(String filePath, int line, int column) async {
    final unit = await _resolvedUnit(filePath);
    if (unit == null) throw StateError(AppStrings.cantAnalyze(filePath));
    final offset = unit.lineInfo.getOffsetOfLine(line - 1) + column - 1;
    final declaration = NameUses.declarationAt(unit.unit, offset);
    final element = declaration?.declaredFragment?.element;
    final name = element?.name;
    if (declaration == null || element == null || name == null) {
      throw StateError('No declaration at $line:$column of $filePath');
    }
    return (unit: unit, declaration: declaration, element: element, name: name);
  }

  /// [target]'s uses in each file that has some, with the file's content.
  ///
  /// [renaming] includes the uses inside the declaration itself and, for a
  /// field, its `this.` parameters and their named arguments.
  Future<Map<String, ({String content, List<NameUse> uses})>> _usesOf(
    _Target target, {
    required bool renaming,
  }) async {
    final element = target.element;
    final declaration = target.declaration;
    final uses = <String, ({String content, List<NameUse> uses})>{};
    for (final path in _candidatePaths(element, target.name)) {
      final unit = await _resolvedUnit(path);
      if (unit == null) continue;
      final fileUses = NameUses.usesOf(
        element,
        unit,
        renaming: renaming,
        skip: !renaming && path == target.unit.path
            ? SourceRange(declaration.offset, declaration.length)
            : null,
      );
      if (fileUses.isNotEmpty) {
        uses[path] = (content: unit.content, uses: fileUses);
      }
    }
    return uses;
  }

  /// The files that may use [element], named [name]: its library's for a
  /// private name, else every analyzed file mentioning [name], read only
  /// when it changed since an earlier request.
  Iterable<String> _candidatePaths(Element element, String name) =>
      element.isPrivate
      ? [
          for (final fragment in element.library!.fragments)
            fragment.source.fullName,
        ]
      : _files.mentioning(name);

  /// Tells the analysis about Dart files added, changed or deleted since
  /// the last request, after building it again when the project's
  /// configuration changed.
  Future<void> _refresh() async {
    _restartOnConfigChange();
    final seen = <String>{};
    for (final context in _collection.contexts) {
      for (final path in context.contextRoot.analyzedFiles()) {
        if (!FileTypeUtils.isDartFile(path)) continue;
        seen.add(path);
        final isNew = _refreshed && !_files.knows(path);
        if (_files.update(path, File(path).lastModifiedSync()) || isNew) {
          context.changeFile(path);
        }
      }
    }
    final deleted = [
      for (final path in _files.paths)
        if (!seen.contains(path)) path,
    ];
    for (final path in deleted) {
      _files.remove(path);
      _collection.contextFor(path).changeFile(path);
    }
    _units.forget(deleted);
    _refreshed = true;
    await _analysis.applyChanges();
  }

  /// Builds the analysis again, dropping what it kept, when the project's
  /// configuration files changed since the last refresh.
  void _restartOnConfigChange() {
    final paths = ProjectPaths(_projectPath);
    final stamps = [
      for (final path in [
        paths.pubspec,
        paths.analysisOptions,
        p.join(_projectPath, DartPackageConfig.file),
      ])
        _modifiedOrNull(path),
    ].join(' ');
    final changed = _configStamps != null && stamps != _configStamps;
    _configStamps = stamps;
    if (!changed) return;
    unawaited(_collection.dispose());
    _analysis = OverlayAnalysis(projectPath: _projectPath, sdkPath: _sdkPath);
    _units = ResolvedUnits(_collection);
    _files = FileTexts();
    _refreshed = false;
  }

  /// When the file at [path] was last modified; null when it is missing.
  static DateTime? _modifiedOrNull(String path) {
    final file = File(path);
    return file.existsSync() ? file.lastModifiedSync() : null;
  }

  /// [path] resolved, or null when it can't be.
  Future<ResolvedUnitResult?> _resolvedUnit(String path) async {
    final AnalysisContext context;
    try {
      context = _collection.contextFor(path);
    } on StateError {
      return null;
    }
    final result = await context.currentSession.getResolvedUnit(path);
    return result is ResolvedUnitResult ? result : null;
  }
}
