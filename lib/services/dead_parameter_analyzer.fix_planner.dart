part of 'dead_parameter_analyzer.dart';

/// A dead parameter whose declaration the [_FixPlanner] found: its node,
/// the reads of it and the value written in their place.
class _Dead {
  _Dead(this.candidate, this.node, this.uses, this.line, this.value);

  /// What every call gives it.
  final _Candidate candidate;

  /// The 1-based line declaring it.
  final int line;

  /// Its declaration.
  final FormalParameter node;

  /// The reads of it in its function, its declaration left out.
  final List<SimpleIdentifier> uses;

  /// Its value, as its function's library writes it.
  final _ValueCode value;
}

/// Plans, in one file declaring functions with dead parameters, each
/// function's findings and the fix removing them: the parameters dropped
/// from its declaration (a field's set in its initializer list instead),
/// their value written where it reads them, and their arguments dropped
/// from each call.
class _FixPlanner {
  _FixPlanner(String projectPath, this._file, this._layers)
    : _paths = ProjectPaths(projectPath),
      _ignores = ParsedSourceFile(
        _file.path,
        _file.content,
        ignoreName: DeadParameterAnalyzer.ignoreName,
      ),
      _lines = _file.content.split('\n');

  final ResolvedUnitResult _file;

  /// The dependencies between the files of `lib`, which a fix importing
  /// a library must not give a new Layers issue.
  final _Layers _layers;

  /// What the file's `// ignore:` comments skip.
  final ParsedSourceFile _ignores;

  /// The file's lines.
  final List<String> _lines;

  final ProjectPaths _paths;

  /// The findings of [callable]'s parameters among [candidates], with
  /// their fix, or why it has none; null when none is a finding: each
  /// skipped by an ignore comment or never read, as fCheck reports a
  /// parameter its function never reads.
  ({List<DeadParameter> parameters, SourceFix? fix})? plan(
    _Callable callable,
    List<_Candidate> candidates,
  ) {
    final declaration = _declarationOf(callable.element);
    final list = declaration == null ? null : _parametersOf(declaration);
    if (declaration == null || list == null || _ignores.isIgnored) return null;
    final declarationLine = _ignores.lineOf(declaration);
    final dead = <_Dead>[];
    for (final candidate in candidates) {
      final node = list.parameters
          .where((parameter) => parameter.name?.lexeme == candidate.name)
          .firstOrNull;
      final element = node?.declaredFragment?.element;
      if (node == null || element == null) continue;
      final line = _file.lineInfo.lineAt(node.name?.offset ?? node.offset);
      if (_isIgnoredAt(line) || _isIgnoredAt(declarationLine)) continue;
      final uses = _usesOf(declaration, list, element);
      if (uses.isEmpty && node is! FieldFormalParameter) continue;
      dead.add(_Dead(candidate, node, uses, line, _valueOf(candidate, node)));
    }
    if (dead.isEmpty) return null;
    final function = _functionName(callable.element);
    final functionKey = '${_relative(_file.path)}:${declaration.offset}';
    final alone = <_Dead, SourceFix>{};
    final noFix = <_Dead, String>{};
    for (final parameter in dead) {
      try {
        alone[parameter] = _fix(callable, declaration, list, [
          parameter,
        ], function);
      } on _NoFix catch (refusal) {
        noFix[parameter] = refusal.reason;
      }
    }
    return (
      parameters: [
        for (final parameter in dead)
          DeadParameter(
            name: parameter.candidate.name,
            function: function,
            location: SourceLocation(_file.path, parameter.line),
            kind: parameter.candidate.kind,
            value: _shown(parameter),
            callCount: callable.sites.length,
            functionKey: functionKey,
            fix: alone[parameter],
            noFix: noFix[parameter],
          ),
      ],
      fix: _together(callable, declaration, list, alone, function),
    );
  }

  /// The fix removing at once every parameter of [alone], each removable
  /// by itself; null when they can't be removed together.
  SourceFix? _together(
    _Callable callable,
    AstNode declaration,
    FormalParameterList list,
    Map<_Dead, SourceFix> alone,
    String function,
  ) {
    if (alone.length <= 1) return alone.values.firstOrNull;
    try {
      return _fix(callable, declaration, list, alone.keys.toList(), function);
    } on _NoFix {
      return null;
    }
  }

  /// The fix removing [dead], parameters of [callable] declared by
  /// [declaration] in [list]; throws a [_NoFix] when code can't make it.
  SourceFix _fix(
    _Callable callable,
    AstNode declaration,
    FormalParameterList list,
    List<_Dead> dead,
    String function,
  ) {
    for (final parameter in dead) {
      if (parameter.value.noFix case final reason?) throw _NoFix(reason);
    }
    final path = _relative(_file.path);
    final inliner = _UseInliner(_file.content, path);
    final edits = <SourceEdit>[
      _parameterListEdit(list, {for (final parameter in dead) parameter.node}),
      ?_initializerEdit(declaration, list, dead),
      ...inliner.inlineAll({
        for (final parameter in dead)
          for (final use in parameter.uses) use: parameter.value,
      }),
      ..._callEdits(callable, {
        for (final parameter in dead)
          if (parameter.candidate.kind == DeadParameterKind.sameValue)
            parameter.candidate.name,
      }),
    ];
    _checkApart(edits);
    final placed = _importsInLibrary(edits);
    _layers.check(_libraryPath, _libraryContent(), placed);
    final names = dead.map((parameter) => parameter.candidate.name).join(', ');
    return SourceFix(
      AppStrings.removeParameter,
      placed,
      done: 'Removed $names from $function',
    );
  }

  /// [edits] with the imports they need added to the library the file is
  /// part of, a part having no imports of its own; [edits] in a library.
  List<SourceEdit> _importsInLibrary(List<SourceEdit> edits) {
    final path = _relative(_file.path);
    if (_libraryPath == path) return edits;
    final imports = <String>{};
    return [
      for (final edit in edits)
        if (edit.path == path && edit.importUri != null) ...[
          SourceEdit(path, edit.offset, edit.original, edit.replacement),
          if (imports.add(edit.importUri!))
            SourceEdit(_libraryPath, 0, '', '', importUri: edit.importUri),
        ] else
          edit,
    ];
  }

  /// The project-relative path of the library the file belongs to: the
  /// file itself, or the library it is part of.
  String get _libraryPath =>
      _relative(_file.libraryElement.firstFragment.source.fullName);

  /// The code of the library the file belongs to.
  String _libraryContent() => _libraryPath == _relative(_file.path)
      ? _file.content
      : File(_file.libraryElement.firstFragment.source.fullName)
            .readAsStringSync();

  /// The edits dropping the arguments of the parameters [names] from each
  /// call of [callable]; throws a [_NoFix] when a generated file calls it.
  List<SourceEdit> _callEdits(_Callable callable, Set<String> names) {
    if (names.isEmpty) return const [];
    return [
      for (final site in callable.sites)
        if (site.isHandWritten)
          ...site.removing(names, _relative(site.path))
        else
          throw const _NoFix('a generated file calls it'),
    ];
  }

  /// The edit setting [dead]'s field parameters in [declaration]'s
  /// initializer list, as they leave [list]; null for none.
  SourceEdit? _initializerEdit(
    AstNode declaration,
    FormalParameterList list,
    List<_Dead> dead,
  ) {
    final fields = [
      for (final parameter in dead)
        if (parameter.node is FieldFormalParameter) parameter,
    ];
    if (fields.isEmpty || declaration is! ConstructorDeclaration) return null;
    final imports = {for (final field in fields) ?field.value.importUri};
    if (imports.length > 1) {
      throw const _NoFix('its fields\' values need several imports');
    }
    final assignments = [
      for (final field in fields)
        '${field.node.name!.lexeme} = ${field.value.code}',
    ].join(', ');
    final initializers = declaration.initializers;
    return initializers.isEmpty
        ? SourceEdit(
            _relative(_file.path),
            list.end,
            '',
            ' : $assignments',
            importUri: imports.firstOrNull,
          )
        : SourceEdit(
            _relative(_file.path),
            initializers.first.offset,
            '',
            '$assignments, ',
            importUri: imports.firstOrNull,
          );
  }

  /// The edit writing [list] without the parameters [removed], each group
  /// kept in its brackets, the trailing comma kept where one was.
  SourceEdit _parameterListEdit(
    FormalParameterList list,
    Set<FormalParameter> removed,
  ) {
    final kept = [
      for (final parameter in list.parameters)
        if (!removed.contains(parameter)) parameter,
    ];
    final close = list.rightDelimiter ?? list.rightParenthesis;
    final comma = close.previous?.type == TokenType.COMMA ? ',' : '';
    String group(Iterable<FormalParameter> parameters) =>
        parameters.map(_source).join(', ');
    final required = kept.where((parameter) => parameter.isRequiredPositional);
    final positional = kept.where(
      (parameter) => parameter.isOptionalPositional,
    );
    final named = kept.where((parameter) => parameter.isNamed);
    final parts = [
      if (required.isNotEmpty) group(required),
      if (positional.isNotEmpty) '[${group(positional)}$comma]',
      if (named.isNotEmpty) '{${group(named)}$comma}',
    ];
    final ending = positional.isEmpty && named.isEmpty && kept.isNotEmpty
        ? comma
        : '';
    final start = list.leftParenthesis.end;
    final end = list.rightParenthesis.offset;
    return SourceEdit(
      _relative(_file.path),
      start,
      _file.content.substring(start, end),
      '${parts.join(', ')}$ending',
    );
  }

  /// Throws a [_NoFix] when two of [edits] change the same code, such as
  /// a call of the function inside a branch a value folds.
  static void _checkApart(List<SourceEdit> edits) {
    for (var i = 0; i < edits.length; i++) {
      for (var j = i + 1; j < edits.length; j++) {
        final (a, b) = (edits[i], edits[j]);
        if (a.path == b.path && a != b && a.overlaps(b)) {
          throw const _NoFix('its changes meet: fix the others first');
        }
      }
    }
  }

  /// The declaration of [element] in the file; null when not found.
  AstNode? _declarationOf(ExecutableElement element) {
    final finder = _DeclarationFinder(element);
    _file.unit.accept(finder);
    return finder.found;
  }

  /// Whether 1-based [line] ends with a comment skipping the analyzer, or
  /// follows one alone on its line.
  bool _isIgnoredAt(int line) =>
      _ignores.hasIgnoreOn(line) ||
      line > 1 &&
          _ignores.hasIgnoreOn(line - 1) &&
          _lines[line - _previousLine].trim().startsWith('//');

  /// The index in [_lines] of the line before a 1-based line.
  static const int _previousLine = 2;

  /// The project-relative path of the file at [path].
  String _relative(String path) => _paths.relativeOf(path);

  /// The value [parameter] always has, as the finding shows it.
  String _shown(_Dead parameter) =>
      parameter.candidate.sample?.source ??
      switch (parameter.node.defaultClause?.value) {
        final value? => _source(value),
        null => 'null',
      };

  /// The code of [node], as written.
  String _source(AstNode node) =>
      _file.content.substring(node.offset, node.end);

  /// The reads of [parameter] in [declaration], outside its parameter
  /// [list].
  List<SimpleIdentifier> _usesOf(
    AstNode declaration,
    FormalParameterList list,
    FormalParameterElement parameter,
  ) {
    final finder = _UseFinder(parameter, list);
    declaration.accept(finder);
    return finder.uses;
  }

  /// [candidate]'s value, as the function's library writes it, declared
  /// by [node].
  _ValueCode _valueOf(_Candidate candidate, FormalParameter node) {
    if (candidate.sample?.value case final value?) return value;
    final fallback = node.defaultClause?.value;
    final library = _file.unit.declaredFragment;
    return fallback == null || library == null
        ? _ValueCode.nullValue()
        : _ValueCode.of(fallback, _file.content, library, isDefault: true);
  }

  /// [element] as code calls it: `Badge()`, `Badge.small()`,
  /// `GitDiffStats.parseNumstat()`.
  static String _functionName(ExecutableElement element) {
    final owner = switch (element.enclosingElement) {
      InstanceElement(:final name?) => '$name.',
      _ => '',
    };
    if (element is ConstructorElement) {
      final name = element.name;
      return name == null || name == _unnamedConstructor
          ? '${owner.substring(0, owner.length - 1)}()'
          : '$owner$name()';
    }
    return '$owner${element.name}()';
  }

  /// The name of a class's unnamed constructor.
  static const String _unnamedConstructor = 'new';

  /// The parameters [declaration] declares; null for none.
  static FormalParameterList? _parametersOf(AstNode declaration) =>
      switch (declaration) {
        ConstructorDeclaration(:final parameters) => parameters,
        MethodDeclaration(:final parameters) => parameters,
        FunctionDeclaration(:final functionExpression) =>
          functionExpression.parameters,
        _ => null,
      };
}

/// Finds the declaration of an element in a file.
class _DeclarationFinder extends RecursiveAstVisitor<void> {
  _DeclarationFinder(ExecutableElement element)
    : _key = _Callable.keyOf(element);

  /// The declaration found; null until found.
  AstNode? found;

  /// What tells the element searched apart.
  final String _key;

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    _check(node, node.declaredFragment?.element);
    super.visitConstructorDeclaration(node);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _check(node, node.declaredFragment?.element);
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _check(node, node.declaredFragment?.element);
    super.visitMethodDeclaration(node);
  }

  /// Takes [node] when it declares [element], the element searched.
  void _check(AstNode node, Element? element) {
    if (element != null && _Callable.keyOf(element) == _key) found ??= node;
  }
}

/// Finds the reads of [_parameter] outside its parameter list [_list].
class _UseFinder extends RecursiveAstVisitor<void> {
  _UseFinder(this._parameter, this._list);

  /// The reads found.
  final List<SimpleIdentifier> uses = [];

  final FormalParameterList _list;

  final Element _parameter;

  @override
  void visitFormalParameterList(FormalParameterList node) {
    if (node != _list) super.visitFormalParameterList(node);
  }

  @override
  void visitComment(Comment node) {
    // A doc comment's [name] names the parameter, reading nothing
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.element?.baseElement == _parameter) uses.add(node);
    super.visitSimpleIdentifier(node);
  }
}
