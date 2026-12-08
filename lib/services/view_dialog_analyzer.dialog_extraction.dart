part of 'view_dialog_analyzer.dart';

/// What Extract Dialog makes of a dialog, named by the user: the [edits]
/// to the view, the [created] file, and the base of the name proposed.
typedef _Draft = ({
  List<RepeatedSettingsEdit> edits,
  Map<String, String> created,
  String nameBase,
});

/// Extract Dialog's [_Draft] for a dialog, or why code can't make it.
typedef _Plan = ({_Draft? draft, String? noFix});

/// Plans Extract Dialog: the widget a view's dialog builder returns
/// moves into a new `StatelessWidget` in the dialogs folder, the
/// builder's context becoming its `build`'s, and every value it reads
/// from the view (a local, a field or method of the view, one of its
/// widget's fields) a field the view passes; the view calls the new
/// widget instead, and drops the imports only the dialog used.
///
/// Code can't move a dialog that changes the view's state, reads its
/// `context`, `mounted` or other `State` members, or names something
/// private to the view or declared in it, which the dialog would have to
/// import back: the plan says why instead.
class _DialogExtraction extends RecursiveAstVisitor<void> {
  _DialogExtraction._(this._finder, this._dialog, this._parameters);

  /// The name of `build`'s context, which the builder's becomes.
  static const String _contextName = 'context';

  /// Flutter's base class of a widget's state.
  static const String _stateClass = 'State';

  /// The `State` getter of the widget it belongs to.
  static const String _widgetGetter = 'widget';

  /// Names a field of the new widget can't take.
  static const Set<String> _reservedNames = {'build', _contextName, 'key'};

  /// Added to a field name that is a keyword or reserved.
  static const String _nameSuffix = 'Value';

  /// The framework classes the new widget's code names.
  static const List<String> _frameworkNames = [
    'BuildContext',
    'StatelessWidget',
    'Widget',
  ];

  /// The suffix of the proposed name.
  static const String _dialogSuffix = 'Dialog';

  /// What a view's name ends with, left out of the proposed name.
  static final RegExp _viewSuffix = RegExp(r'(?:Screen|Page|View)$');

  /// Why a builder passed by name can't move.
  static const String _byName =
      'No automatic fix: its builder is not written in place.';

  /// Why a builder running code before returning its dialog can't move.
  static const String _runsCode =
      'No automatic fix: its builder runs code before returning the dialog.';

  /// Why a dialog changing the view's state can't move.
  static const String _changesState =
      'No automatic fix: it changes the view\'s state.';

  /// Why a project without a package name can't import the new file.
  static const String _noPackage =
      'No automatic fix: the project has no package name.';

  final _DialogFinder _finder;

  /// The widget the builder returns.
  final Expression _dialog;

  /// The builder's parameters: its context first.
  final List<Element> _parameters;

  /// The values the dialog reads from the view, by field name.
  final Map<String, _Capture> _captures = {};

  /// Replacements in the dialog's code, by offset in its unit.
  final Map<int, (int, String)> _replacements = {};

  /// The types the fields name, which the new file imports.
  final List<Element> _typeElements = [];

  /// Why code can't move the dialog; null while it can.
  String? _refusal;

  /// Extract Dialog's plan for the dialog opened with [arguments], in a
  /// unit [finder] reads, inside [owner] when it is in a class.
  static _Plan plan(
    _DialogFinder finder,
    ArgumentList arguments, {
    required String? owner,
  }) {
    final builder = _DialogFinder.builderOf(arguments);
    if (builder is! FunctionExpression) return (draft: null, noFix: _byName);
    final dialog = _DialogFinder.returnedBy(builder);
    if (dialog == null) return (draft: null, noFix: _runsCode);
    final extraction = _DialogExtraction._(finder, dialog, [
      for (final parameter in builder.parameters?.parameters ?? const [])
        ?parameter.declaredFragment?.element,
    ]);
    dialog.accept(extraction);
    return extraction._planned(owner);
  }

  @override
  void visitComment(Comment node) {
    // Doc comment references need nothing
  }

  @override
  void visitNamedType(NamedType node) {
    super.visitNamedType(node);
    final element = node.element;
    if (element is TypeParameterElement && !_isInside(element)) {
      _refuse('No automatic fix: it names the type parameter ${node.name}.');
    } else if (element != null && _isTheView(element)) {
      _refuseDeclared(node.name.lexeme);
    }
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    super.visitSimpleIdentifier(node);
    // A name written to resolves on its assignment
    final parent = node.parent;
    final write = parent is PropertyAccess && parent.target is ThisExpression
        ? parent.parent
        : parent;
    final element = switch (write) {
      CompoundAssignmentExpression(:final writeElement) when _isWritten(node) =>
        writeElement,
      _ => node.element,
    };
    if (element == null || element is PrefixElement || _isMemberName(node)) {
      return;
    }
    final index = _parameters.indexOf(element);
    if (index == 0) {
      if (node.name != _contextName) _replace(node, _contextName);
      return;
    }
    if (index > 0) {
      _refuse('No automatic fix: it reads the builder\'s ${node.name}.');
      return;
    }
    if (_isInside(element)) return;
    final enclosing = element.enclosingElement;
    switch (element) {
      case LocalVariableElement() ||
          FormalParameterElement() ||
          LocalFunctionElement():
        if (_isWritten(node)) return _refuse(_changesState);
        _capture(node.name, _typeOf(element), node.name, node);
      // Read without a target, a member is the view's own, its
      // extension's included
      case _
          when enclosing is InterfaceElement || enclosing is ExtensionElement:
        _member(node, element, enclosing!);
      case _ when _isTheView(element):
        _refuseDeclared(node.name);
    }
  }

  @override
  void visitSuperExpression(SuperExpression node) =>
      _refuse('No automatic fix: it calls the view\'s super class.');

  @override
  void visitThisExpression(ThisExpression node) {
    final parent = node.parent;
    final isMember =
        (parent is PropertyAccess && parent.target == node) ||
        (parent is MethodInvocation && parent.target == node);
    if (!isMember) _refuse('No automatic fix: it passes the view on.');
  }

  /// The source of [type], recording the classes it names; null when it
  /// names one the new file can't import.
  String? _typeSource(DartType type) {
    final elements = <Element>[];
    if (!_typeElementsOf(type, elements)) return null;
    for (final element in elements) {
      if (_isTheView(element) || element.isPrivate) return null;
    }
    _typeElements.addAll(elements);
    return type.getDisplayString();
  }

  /// Adds the declarations [type] names to [into], written expanded as
  /// [DartType.getDisplayString] writes it, a typedef's own type in its
  /// place; false when it names a type parameter or an unknown type,
  /// which the new file can't write.
  static bool _typeElementsOf(DartType type, List<Element> into) {
    return switch (type) {
      TypeParameterType() || InvalidType() => false,
      InterfaceType(:final element, :final typeArguments) =>
        (into..add(element)).isNotEmpty &&
            typeArguments.every((t) => _typeElementsOf(t, into)),
      FunctionType(
        :final returnType,
        :final formalParameters,
        :final typeParameters,
      ) =>
        typeParameters.isEmpty &&
            _typeElementsOf(returnType, into) &&
            formalParameters.every((p) => _typeElementsOf(p.type, into)),
      RecordType(:final positionalFields, :final namedFields) =>
        positionalFields.every((f) => _typeElementsOf(f.type, into)) &&
            namedFields.every((f) => _typeElementsOf(f.type, into)),
      _ => true,
    };
  }

  /// The type of [element], a local, parameter or local function.
  static DartType _typeOf(Element element) => switch (element) {
    VariableElement(:final type) => type,
    ExecutableElement(:final type) => type,
    _ => throw StateError('No type for $element'),
  };

  /// Records the value [argument] the view passes as the field [name] of
  /// [type], replacing [node] (or [replaced], when it covers more) by the
  /// field's name, which it returns; null when the value can't move.
  String? _capture(
    String name,
    DartType type,
    String argument,
    AstNode node, {
    AstNode? replaced,
  }) {
    final field = safeIdentifier(
      name.replaceFirst(RegExp('^_+'), ''),
      suffix: _nameSuffix,
      reserved: _reservedNames,
    );
    final source = _typeSource(type);
    if (source == null) {
      _refuse(
        'No automatic fix: the type of $argument, '
        '${type.getDisplayString()}, can\'t be named in its own file.',
      );
      return null;
    }
    if (_captures[field] case final other? when other.argument != argument) {
      _refuse(
        'No automatic fix: ${other.argument} and $argument would share '
        'the name $field.',
      );
      return null;
    }
    _captures[field] = _Capture(field, source, argument);
    final range = replaced ?? node;
    if (range.toSource() != field) _replace(range, field);
    return field;
  }

  /// Whether [element] is declared in the dialog's own code.
  bool _isInside(Element element) {
    final fragment = element.firstFragment;
    final offset = fragment.nameOffset ?? fragment.offset;
    return fragment.libraryFragment?.source.fullName == _finder.unit.path &&
        offset >= _dialog.offset &&
        offset < _dialog.end;
  }

  /// Whether [element] is declared in the view's library.
  bool _isTheView(Element element) =>
      element.library == _finder.library.element &&
      element is! LocalVariableElement &&
      element is! FormalParameterElement &&
      element is! LocalFunctionElement &&
      element is! TypeParameterElement;

  /// Whether [node] names a member of something written before it:
  /// `b` in `a.b`, `a.b()`, `..b` or `Foo.b()`; not after `this.`.
  static bool _isMemberName(SimpleIdentifier node) => switch (node.parent) {
    PrefixedIdentifier(:final identifier) => identifier == node,
    PropertyAccess(:final propertyName, :final realTarget) =>
      propertyName == node && realTarget is! ThisExpression,
    MethodInvocation(:final methodName, :final realTarget, :final isCascaded) =>
      methodName == node &&
          (isCascaded || (realTarget != null && realTarget is! ThisExpression)),
    ConstructorName() => true,
    _ => false,
  };

  /// Whether [node] is written to: assigned, or incremented.
  static bool _isWritten(SimpleIdentifier node) {
    final parent = node.parent;
    final target = parent is PropertyAccess && parent.target is ThisExpression
        ? parent
        : node;
    return switch (target.parent) {
      AssignmentExpression(:final leftHandSide) => leftHandSide == target,
      PrefixExpression(:final operand, :final operator) =>
        operand == target && operator.type.isIncrementOperator,
      PostfixExpression(:final operand) => operand == target,
      _ => false,
    };
  }

  /// Records the use of [element], a member of [owner] the dialog reads
  /// without a target: the view's own field or method (or its
  /// extension's), its widget's field through `widget`, or another `State`
  /// member, which can't move.
  void _member(SimpleIdentifier node, Element element, Element owner) {
    final parent = node.parent;
    // `this.x` is replaced whole
    final replaced = parent is PropertyAccess && parent.target is ThisExpression
        ? parent
        : parent is MethodInvocation && parent.target is ThisExpression
        ? null
        : node;
    if (owner.name == _stateClass && element.name == _widgetGetter) {
      _widgetField(node);
    } else if (owner.name == _stateClass) {
      _refuse('No automatic fix: it reads the view\'s ${node.name}.');
    } else if (_isWritten(node) || element is SetterElement) {
      _refuse(_changesState);
    } else if (element is MethodElement) {
      if (element.typeParameters.isNotEmpty) {
        _refuse('No automatic fix: it calls the generic method ${node.name}.');
      } else {
        _capture(node.name, element.type, node.name, node, replaced: replaced);
      }
    } else if (element is ExecutableElement) {
      _capture(
        node.name,
        element.returnType,
        node.name,
        node,
        replaced: replaced,
      );
    }
  }

  /// The plan once the dialog is read: the new file and the edits to the
  /// view, or why code can't make them.
  _Plan _planned(String? owner) {
    final packageName = _finder.packageName;
    if (packageName == null) _refuse(_noPackage);
    final library = _finder.library;
    final unit = _finder.unit;
    final framework = [
      for (final name in _frameworkNames)
        unit.libraryFragment.scope.lookup(name).getter,
    ];
    if (framework.contains(null)) {
      _refuse('No automatic fix: the view doesn\'t see Flutter\'s widgets.');
    }
    final dialogsFolder = CodeCategory.dialogs.directories.first;
    final newPath = p.join(
      _finder.projectPath,
      dialogsFolder,
      '${RepeatedSettingsFix.widgetFile}.dart',
    );
    final references = <DartReference>[
      ...DartReferenceCollector.collect(_dialog).where((r) => r.needsImport),
      for (final element in [..._typeElements, ...framework.nonNulls])
        (element: element, top: element, prefix: null, needsImport: true),
    ];
    // The members of the view's extension the dialog reads, it is passed
    final extension = _dialog
        .thisOrAncestorOfType<ExtensionDeclaration>()
        ?.declaredFragment
        ?.element;
    final needed = <(ResolvedUnitResult, ImportDirective)>[];
    for (final reference in references) {
      final from = reference.top.library;
      if (from == null ||
          from.uri == ImportScope.dartCore ||
          reference.top == extension) {
        continue;
      }
      if (from == library.element) {
        _refuseDeclared(reference.top.name ?? '');
        continue;
      }
      final provider = ImportScope.providing(library, reference);
      if (provider == null) {
        _refuse(
          'No automatic fix: no import of the view names '
          '${reference.top.name} as the dialog does.',
        );
      } else if (!needed.contains(provider)) {
        needed.add(provider);
      }
    }
    final refusal = _refusal;
    if (refusal != null) return (draft: null, noFix: refusal);

    final importUri = packageUriOf(
      packageName!,
      p.posix.join(
        p.posix.relative(dialogsFolder, from: ProjectPaths.libFolder),
        '${RepeatedSettingsFix.widgetFile}.dart',
      ),
    );
    final directives = {
      for (final (from, directive) in needed)
        ImportScope.directiveFor(from, directive, newPath),
    }.toList()..sort(compareDirectiveLines);
    final edits = [
      _callEdit(importUri),
      ..._unusedImports(needed),
      // A part's imports are its library's
      if (unit.path != library.element.firstFragment.source.fullName)
        _importEdit(library.element.firstFragment.source.fullName, importUri),
    ];
    final base = (owner ?? '').replaceFirst(_viewSuffix, '');
    return (
      draft: (
        edits: edits,
        created: {
          p.posix.join(dialogsFolder, '${RepeatedSettingsFix.widgetFile}.dart'):
              _widgetCode(directives, owner),
        },
        nameBase: '$base$_dialogSuffix',
      ),
      noFix: null,
    );
  }

  /// The edit making the view call the new widget, importing it from
  /// [importUri] unless the view is a part.
  RepeatedSettingsEdit _callEdit(String importUri) {
    final unit = _finder.unit;
    final isPart =
        unit.path != _finder.library.element.firstFragment.source.fullName;
    final arguments = [
      for (final capture in _captures.values)
        '${capture.name}: ${capture.argument}',
    ];
    return RepeatedSettingsEdit(
      _finder.relativePath,
      _dialog.offset,
      unit.content.substring(_dialog.offset, _dialog.end),
      '${arguments.isEmpty ? 'const ' : ''}'
      '${RepeatedSettingsFix.widgetName}(${arguments.join(', ')})',
      importUri: isPart ? null : importUri,
    );
  }

  /// An edit changing nothing at the end of the file at [path], absolute,
  /// importing [importUri] there.
  RepeatedSettingsEdit _importEdit(String path, String importUri) {
    final content = _finder.library.units
        .firstWhere((unit) => unit.path == path)
        .content;
    return RepeatedSettingsEdit(
      _finder.relativeOf(path),
      content.length,
      '',
      '',
      importUri: importUri,
    );
  }

  /// The edits removing the imports of [needed] nothing but the dialog
  /// uses in the view's library.
  Iterable<RepeatedSettingsEdit> _unusedImports(
    List<(ResolvedUnitResult, ImportDirective)> needed,
  ) sync* {
    final outside = [
      for (final unit in _finder.library.units)
        ...DartReferenceCollector.collect(
          unit.unit,
          skip: {_dialog},
        ).where((r) => r.needsImport),
    ];
    for (final (unit, directive) in needed) {
      if (outside.any((r) => ImportScope.provides(directive, r))) continue;
      final content = unit.content;
      final start = TextOffsets.lineStartOf(content, directive.offset);
      final end = TextOffsets.lineEndAfter(content, directive.end);
      yield RepeatedSettingsEdit(
        _finder.relativeOf(unit.path),
        start,
        content.substring(start, end),
        '',
      );
    }
  }

  /// Replaces [node]'s code in the dialog by [text].
  void _replace(AstNode node, String text) =>
      _replacements[node.offset] = (node.length, text);

  /// Records why code can't move the dialog, the first reason found.
  void _refuse(String why) => _refusal ??= why;

  /// Refuses a dialog naming [name], declared in the view.
  void _refuseDeclared(String name) => _refuse(
    Identifier.isPrivateName(name)
        ? 'No automatic fix: it uses $name, private to the view.'
        : 'No automatic fix: it uses $name, declared in the view.',
  );

  /// Records the use of the view's widget's field written `widget.x`, or
  /// its method called `widget.x()`; refuses any other use of `widget`.
  void _widgetField(SimpleIdentifier node) {
    switch (node.parent) {
      case PrefixedIdentifier(:final identifier, :final staticType?) &&
          final read:
        _capture(
          identifier.name,
          staticType,
          read.toSource(),
          node,
          replaced: read,
        );
      case MethodInvocation(:final methodName, :final target)
          when target == node:
        final element = methodName.element;
        final type = switch (element) {
          MethodElement(:final type) => type,
          ExecutableElement(:final returnType) => returnType,
          _ => null,
        };
        if (type == null) {
          _refuse('No automatic fix: it calls widget.${methodName.name}.');
          return;
        }
        final argument = '$_widgetGetter.${methodName.name}';
        // `widget.x(…)` calls the field `x(…)`
        if (_capture(methodName.name, type, argument, node) case final field?) {
          _replacements[node.offset] = (methodName.end - node.offset, field);
        }
      default:
        _refuse('No automatic fix: it passes the view\'s widget on.');
    }
  }

  /// The new widget's code: [directives], then the class taking the
  /// captured values and building the dialog, written for [owner].
  String _widgetCode(List<String> directives, String? owner) {
    final view = owner == null ? 'the view' : '`$owner`';
    final dialog = TextOffsets.applyEdits(
      _finder.unit.content.substring(_dialog.offset, _dialog.end),
      {
        for (final MapEntry(key: offset, value: edit) in _replacements.entries)
          offset - _dialog.offset: edit,
      },
    );
    final name = RepeatedSettingsFix.widgetName;
    final parameters = [
      'super.key',
      for (final capture in _captures.values) 'required this.${capture.name}',
    ];
    return [
      ...directives,
      '',
      '/// The dialog $view opens.',
      'class $name extends StatelessWidget {',
      '  /// Creates the dialog.',
      '  const $name({${parameters.join(', ')}});',
      for (final capture in _captures.values) ...[
        '',
        '  /// What $view passes as `${capture.argument}`.',
        '  final ${capture.type} ${capture.name};',
      ],
      '',
      '  @override',
      '  Widget build(BuildContext $_contextName) => $dialog;',
      '}',
      '',
    ].join('\n');
  }
}
