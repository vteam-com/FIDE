part of 'repeated_settings_analyzer.dart';

/// Reads resolved files for the [RepeatedSettingsAnalyzer]: the widgets they build with
/// their styling settings, the numbers in those settings, and the numeric
/// constants the project defines.
class _CallCollector {
  _CallCollector(this.projectPath, {this.views = const {}});

  /// Numbers too common to stand for a constant: none, one, minus one.
  static const Set<num> _plainNumbers = {0, 1, -1};

  /// Root of the project, which locations are relative to.
  final String projectPath;

  /// The project-relative paths of its views, the files declaring a
  /// screen, as [FileLayoutAnalyzer.viewsOf] finds them.
  final Set<String> views;

  /// The widgets built, in file order.
  final List<_WidgetCall> calls = [];

  /// The numeric constants of the project, by value.
  final Map<num, List<_Constant>> constants = {};

  /// Every name a file of the project sees: what a new widget can't be
  /// called.
  final Set<String> takenNames = {};

  /// The libraries whose names [takenNames] holds.
  final Set<LibraryElement> _namedLibraries = {};

  /// The numbers written in styling settings.
  final List<_LiteralUse> literals = [];

  /// Collects what [result] builds and declares.
  void collect(ResolvedUnitResult result) {
    final unit = result.unit;
    final path = ProjectPaths(projectPath).relativeOf(result.path);
    final file = _SourceFile(result);
    for (final library in [
      result.libraryElement,
      for (final import in result.libraryFragment.libraryImports)
        ?import.importedLibrary,
    ]) {
      if (_namedLibraries.add(library)) {
        takenNames.addAll(library.exportNamespace.definedNames2.keys);
      }
    }
    for (final node in _NodeLister.nodesOf(unit)) {
      switch (node) {
        case InstanceCreationExpression():
          _addCall(node, result, path, file);
        case VariableDeclaration(:final isConst, :final initializer?)
            when isConst:
          _addConstant(node, initializer);
      }
    }
  }

  /// Records the widget [node] builds, at [path] in [result], [file],
  /// with its styling settings and the numbers they hold; skips anything
  /// else.
  void _addCall(
    InstanceCreationExpression node,
    ResolvedUnitResult result,
    String path,
    _SourceFile file,
  ) {
    final type = node.staticType;
    if (type is! InterfaceType ||
        !_SettingTypes.isWidget(type) ||
        _SettingTypes.isLayout(type)) {
      return;
    }
    final location = _locationOf(node, result, path);
    final settings = <String, String>{};
    final sources = <String, String>{};
    final choices = <String>{};
    final arguments = <_Argument>[];
    var position = 0;
    for (final argument in node.argumentList.arguments) {
      final name = argument is NamedArgument
          ? argument.name.lexeme
          : '${RepeatedSettingsFinding.positionalPrefix}${position++}';
      arguments.add(_argumentOf(argument, name, result.content));
      final normalized = _stylingOf(argument, result.content);
      if (normalized == null) continue;
      settings[name] = normalized;
      if (_isChoice(argument)) choices.add(name);
      final expression = argument.argumentExpression;
      sources[name] = _SettingCode.collapsed(expression.toSource());
      _addLiterals(
        expression,
        location,
        file.scope,
        '${type.element.name} $name',
      );
    }
    calls.add(
      _WidgetCall(
        widget: node.constructorName.toSource().replaceAll(
          _SettingCode.noise,
          '',
        ),
        location: location,
        settings: settings,
        sources: sources,
        choices: choices,
        isProjectWidget: p.isWithin(
          projectPath,
          type.element.library.firstFragment.source.fullName,
        ),
        arguments: arguments,
        offset: node.offset,
        source: result.content.substring(node.offset, node.end),
        isConst: node.keyword?.keyword == Keyword.CONST,
        mustBeConst: node.inConstantContext,
        file: file,
        element: type.element,
        fitsWidget: _CallSite.fitsWidget(node, result.typeSystem, file),
        isPlain:
            node.constructorName.type.importPrefix == null &&
            node.constructorName.type.typeArguments == null,
        shared: _sharedOf(node, location),
        helper: _CallSite.helperOf(node),
      ),
    );
  }

  /// Where [node], at [path] in [result], builds its widget.
  RepeatedSettingsLocation _locationOf(
    InstanceCreationExpression node,
    ResolvedUnitResult result,
    String path,
  ) => RepeatedSettingsLocation(
    SourceLocation(path, result.lineInfo.getLocation(node.offset).lineNumber),
    className: _CallSite.ownerOf(node.thisOrAncestorOfType<ClassDeclaration>()),
    isInView: views.contains(path),
  );

  /// The [_Argument] [argument] passes as [name], its text read from
  /// [content].
  static _Argument _argumentOf(Argument argument, String name, String content) {
    final value = argument.argumentExpression;
    return _Argument(
      name,
      content.substring(value.offset, value.end),
      field: _CallSite.fieldRead(value),
      parameter: argument.correspondingParameter,
      imported: [
        for (final reference in DartReferenceCollector.collect(value))
          if (reference.needsImport) reference.top,
      ],
      isMovable: _CallSite.isMovable(value),
    );
  }

  /// The normalized code of [argument] when it is a styling setting, read
  /// from [content]; null for any other argument, or one passing state
  /// through, which decides nothing here.
  static String? _stylingOf(Argument argument, String content) {
    final parameterType = argument.correspondingParameter?.type;
    if (parameterType == null || !_SettingTypes.isStyling(parameterType)) {
      return null;
    }
    final normalized = _SettingCode.normalized(
      argument.argumentExpression,
      content,
    );
    return normalized == _SettingCode.stateMark ? null : normalized;
  }

  /// Whether the styling [argument] picks one of a few choices: positional,
  /// or of a choice type.
  static bool _isChoice(Argument argument) {
    final parameterType = argument.correspondingParameter?.type;
    return argument is! NamedArgument ||
        parameterType is InterfaceType &&
            _SettingTypes.isA(parameterType, _SettingTypes.choiceTypes);
  }

  /// The shared widget the class building [node] at [location] is, when
  /// it is one; null otherwise.
  static _SharedWidget? _sharedOf(
    InstanceCreationExpression node,
    RepeatedSettingsLocation location,
  ) {
    final wrappers = _CallSite.wrappersOf(node);
    final buildClass = node
        .thisOrAncestorOfType<ClassDeclaration>()
        ?.declaredFragment
        ?.element;
    return wrappers != null && location.isSharedWidget && buildClass != null
        ? _SharedWidget.of(buildClass, wrappers)
        : null;
  }

  /// Records the public numeric constant [node] declares as
  /// [initializer], at the top level or static in a class, reusable for
  /// the numbers equal to it.
  void _addConstant(VariableDeclaration node, Expression initializer) {
    final value = _SettingCode.numberOf(initializer);
    final element = node.declaredFragment?.element;
    final library = element?.library;
    final owner = node.thisOrAncestorOfType<ClassDeclaration>();
    final name = node.name.lexeme;
    final ownerName = owner?.namePart.typeName.lexeme;
    final isToken = switch (element) {
      TopLevelVariableElement() => _onlyConstants(node.root),
      FieldElement(:final isStatic, :final enclosingElement) =>
        isStatic &&
            enclosingElement is ClassElement &&
            _onlyConstants(enclosingElement),
      _ => false,
    };
    // Locals, private constants and those of a widget or other class are
    // no one else's to reuse
    if (value == null ||
        element == null ||
        library == null ||
        !isToken ||
        _plainNumbers.contains(value) ||
        name.startsWith('_') ||
        (ownerName?.startsWith('_') ?? false)) {
      return;
    }
    constants
        .putIfAbsent(value, () => [])
        .add(
          _Constant(
            ownerName == null ? name : '$ownerName.$name',
            ownerName ?? name,
            library.uri.toString(),
            element.type,
          ),
        );
  }

  /// Whether [holder], a class or a file, declares nothing but constants,
  /// as the tokens of a design system do: `AppIconSize`, not a widget's
  /// own constants.
  static bool _onlyConstants(Object holder) => switch (holder) {
    ClassElement(:final fields, :final methods, :final getters) =>
      methods.isEmpty &&
          fields.every((field) => field.isStatic) &&
          getters.every((getter) => getter.isStatic),
    CompilationUnit(:final declarations) => declarations.every(
      (declaration) =>
          declaration is TopLevelVariableDeclaration &&
          declaration.variables.isConst,
    ),
    _ => false,
  };

  /// Records the numbers written in [expression], a setting at
  /// [location] described by [context].
  void _addLiterals(
    Expression expression,
    RepeatedSettingsLocation location,
    Scope scope,
    String context,
  ) {
    for (final node in _NodeLister.nodesOf(expression)) {
      final value = _SettingCode.numberOf(node);
      if (node is Expression &&
          value != null &&
          !_plainNumbers.contains(value)) {
        final named = node.thisOrAncestorOfType<NamedArgument>();
        final setting = named?.name.lexeme ?? '';
        literals.add(
          _LiteralUse(
            value: value,
            source: node.toSource(),
            offset: node.offset,
            type: node.staticType,
            scope: scope,
            location: location,
            // The nearest name says most: `radius` in `circular(radius: 8)`
            context: '$context $setting',
            setting: setting,
          ),
        );
      }
    }
  }
}
