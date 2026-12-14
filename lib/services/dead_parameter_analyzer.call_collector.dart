part of 'dead_parameter_analyzer.dart';

/// Collects, across the resolved files of a project, every call of a
/// function `lib` declares and what each argument passes, with what hides
/// calls: tear-offs, overrides, subclasses calling a constructor
/// implicitly, redirects; and, in a package for others, its public API.
class _CallCollector extends RecursiveAstVisitor<void> {
  _CallCollector(this.projectPath, {required this.isApp})
    : _paths = ProjectPaths(projectPath);

  /// Whether the project is an app, whose callers are all in the project.
  final bool isApp;

  /// The project's folder.
  final String projectPath;

  /// The project files each hand-written file of `lib` depends on, by
  /// project-relative path, as fCheck's Layers check reads them.
  final Map<String, Set<String>> edges = {};

  /// The project's package name, from its first library; null when it has
  /// none.
  String? packageName;

  /// The functions `lib` declares or calls, by element.
  final Map<String, _Callable> _callables = {};

  /// The functions a call may reach unseen: passed as values, or
  /// constructors a redirect forwards to.
  final Set<String> _escaped = {};

  /// The classes another extends, whose constructors a subclass may call
  /// implicitly or through `super.` parameters.
  final Set<String> _extended = {};

  /// The members overriding or overridden by another, whose signature the
  /// other dictates.
  final Set<String> _overriding = {};

  final ProjectPaths _paths;

  /// The declarations a package's public libraries export.
  final Set<String> _publicApi = {};

  /// The file being collected.
  late ResolvedUnitResult _file;

  /// Whether [_file] is written by hand.
  late bool _isHandWritten;

  /// Whether [_file] is in `lib`.
  late bool _isLib;

  /// Collects the calls and declarations of [result].
  void collect(ResolvedUnitResult result) {
    _file = result;
    _isLib = _isUnder(result.path, ProjectPaths.libFolder);
    _isHandWritten = ParsedSourceFile.isHandWrittenDart(result.path);
    if (_isLib && _isHandWritten) {
      packageName ??= packageOfUri('${result.libraryElement.uri}');
      final relative = _paths.relativeOf(result.path);
      edges[relative] = ImportGraph.dependenciesIn(
        relative,
        result.unit,
        packageName: packageName,
      );
    }
    if (!isApp && _isLib && !_isUnder(result.path, _privateFolder)) {
      _publicApi.addAll(
        result.libraryElement.exportNamespace.definedNames2.values.map(
          _Callable.keyOf,
        ),
      );
    }
    result.unit.accept(this);
  }

  /// The parameters every call of their function gives the same value,
  /// among the functions that can be judged.
  List<_Candidate> candidates() => [
    for (final callable in _callables.values)
      if (_isJudged(callable))
        for (final parameter in callable.element.formalParameters)
          ?_Candidate.of(callable, parameter),
  ];

  @override
  void visitArgumentList(ArgumentList node) {
    if (_executableOf(node.parent) case final callee?) {
      if (_isProjectFunction(callee)) _addCall(callee, node);
    }
    super.visitArgumentList(node);
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if (node.extendsClause?.superclass.element case final InterfaceElement s) {
      _extended.add(_Callable.keyOf(s));
    }
    super.visitClassDeclaration(node);
  }

  @override
  void visitClassTypeAlias(ClassTypeAlias node) {
    if (node.superclass.element case final InterfaceElement superclass) {
      _extended.add(_Callable.keyOf(superclass));
    }
    super.visitClassTypeAlias(node);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element != null) {
      _declare(element);
      if (node.redirectedConstructor?.element case final target?) {
        _escaped
          ..add(_Callable.keyOf(element))
          ..add(_Callable.keyOf(target));
      }
    }
    super.visitConstructorDeclaration(node);
  }

  @override
  void visitConstructorReference(ConstructorReference node) {
    if (node.constructorName.element case final constructor?) {
      _escaped.add(_Callable.keyOf(constructor));
    }
    super.visitConstructorReference(node);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (node.declaredFragment?.element case final ExecutableElement element) {
      _declare(element);
    }
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element != null) {
      _declare(element);
      _addOverride(element);
    }
    super.visitMethodDeclaration(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (element is ExecutableElement &&
        element is! PropertyAccessorElement &&
        !node.inDeclarationContext() &&
        !_isCalledOrNamed(node)) {
      _escaped.add(_Callable.keyOf(element));
    }
    super.visitSimpleIdentifier(node);
  }

  /// The folder of a package's libraries no other package imports.
  static const String _privateFolder = 'lib/src';

  /// Records the call of [callee] with the arguments [node].
  void _addCall(ExecutableElement callee, ArgumentList node) {
    final content = _file.content;
    final target = callee.firstFragment.libraryFragment;
    final inner = node.leftParenthesis.end;
    _callableOf(callee).sites.add(
      _CallSite(
        path: _file.path,
        isLib: _isLib,
        isHandWritten: _isHandWritten,
        innerOffset: inner,
        inner: content.substring(inner, node.rightParenthesis.offset),
        arguments: [
          for (final argument in node.arguments)
            if (argument.correspondingParameter?.baseElement.name
                case final name?)
              _argumentOf(argument.argumentExpression, name, argument, target),
        ],
      ),
    );
  }

  /// Records that a member overriding another dictates neither its own
  /// signature nor the other's.
  void _addOverride(ExecutableElement member) {
    if (member.isStatic || member.name == null) return;
    final owner = member.enclosingElement;
    if (owner is! InterfaceElement) return;
    final inherited = owner.getInheritedMember(
      Name.forLibrary(member.library, member.name!),
    );
    if (inherited == null) return;
    _overriding
      ..add(_Callable.keyOf(member))
      ..add(_Callable.keyOf(inherited));
  }

  /// The argument [expression], [argument] of a call passing the
  /// parameter [name] of a function of the library [target].
  _Argument _argumentOf(
    Expression expression,
    String name,
    AstNode argument,
    LibraryFragment? target,
  ) {
    final constant = expression.computeConstantValue();
    final value = constant?.value;
    final isConstant =
        value != null && constant!.diagnostics.isEmpty && target != null;
    final code = _file.content.substring(expression.offset, expression.end);
    return _Argument(
      parameter: name,
      offset: argument.offset,
      end: argument.end,
      source: code,
      key: isConstant ? '$code|$value' : null,
      value: isConstant
          ? _ValueCode.of(expression, _file.content, target)
          : null,
    );
  }

  /// The [_Callable] of [element], made on first use.
  _Callable _callableOf(ExecutableElement element) =>
      _callables[_Callable.keyOf(element)] ??= _Callable(element.baseElement);

  /// Records that the file collected declares [element].
  void _declare(ExecutableElement element) {
    if (!_isLib || !_isHandWritten) return;
    _callableOf(element)
      ..declarationPath = _file.path
      ..session = _file.session;
  }

  /// The function the arguments of [node] are passed to; null for none
  /// of the project's, such as a function value's.
  static ExecutableElement? _executableOf(AstNode? node) {
    final element = switch (node) {
      MethodInvocation(:final methodName) => methodName.element,
      InstanceCreationExpression(:final constructorName) =>
        constructorName.element,
      SuperConstructorInvocation(:final element) => element,
      RedirectingConstructorInvocation(:final element) => element,
      FunctionExpressionInvocation(:final element) => element,
      DotShorthandInvocation(:final memberName) => memberName.element,
      DotShorthandConstructorInvocation(:final element) => element,
      Annotation(:final element) => element,
      _ => null,
    };
    return element is ExecutableElement ? element.baseElement : null;
  }

  /// Whether [node], naming a function, calls it or names it where no
  /// value is taken: a constructor's name, an import's combinator, a doc
  /// comment's reference, an annotation.
  static bool _isCalledOrNamed(SimpleIdentifier node) => switch (node.parent) {
    MethodInvocation(:final methodName) => methodName == node,
    DotShorthandInvocation(:final memberName) => memberName == node,
    DotShorthandConstructorInvocation() ||
    ConstructorName() ||
    SuperConstructorInvocation() ||
    RedirectingConstructorInvocation() ||
    Combinator() ||
    Annotation() => true,
    _ => node.thisOrAncestorOfType<CommentReference>() != null,
  };

  /// Whether [callable] can be judged: a function `lib` declares by hand,
  /// with no call hidden from the collector, and no public API of a
  /// package.
  bool _isJudged(_Callable callable) {
    final element = callable.element;
    if (callable.declarationPath == null ||
        callable.sites.isEmpty ||
        _escaped.contains(callable.key) ||
        _overriding.contains(callable.key) ||
        element.isAbstract ||
        element is MethodElement && element.isOperator ||
        element is TopLevelFunctionElement &&
            element.name == CodeTaxonomy.mainFunction) {
      return false;
    }
    if (element is ConstructorElement) {
      final owner = element.enclosingElement;
      if (owner is EnumElement || _extended.contains(_Callable.keyOf(owner))) {
        return false;
      }
    }
    return isApp || !_isPublic(element);
  }

  /// Whether [element] is a package's public API: exported by a library
  /// outside `lib/src`, and neither private, `@internal` nor
  /// `@visibleForTesting`, nor inside one that is.
  bool _isPublic(Element element) {
    for (Element? current = element; current != null;) {
      if (current is LocalFunctionElement ||
          (current.name?.startsWith('_') ?? false) ||
          current.metadata.hasInternal ||
          current.metadata.hasVisibleForTesting) {
        return false;
      }
      final owner = current.enclosingElement;
      if (owner is LibraryElement) {
        return _publicApi.contains(_Callable.keyOf(current));
      }
      current = owner;
    }
    return false;
  }

  /// Whether [element] is declared in the project's `lib` folder.
  bool _isProjectFunction(ExecutableElement element) {
    final path = element.firstFragment.libraryFragment.source.fullName;
    return _isUnder(path, ProjectPaths.libFolder);
  }

  /// Whether [path] is inside the project folder [folder], relative.
  bool _isUnder(String path, String folder) =>
      p.isWithin(_paths.absoluteOf(folder), path);
}
