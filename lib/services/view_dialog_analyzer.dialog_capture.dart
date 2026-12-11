part of 'view_dialog_analyzer.dart';

/// Reads the widget a view's dialog builder returns for Extract Dialog:
/// every value it reads from the view (a local, a field or method of the
/// view, one of its widget's fields) becomes a [_Capture], the code
/// naming it a replacement by the field's name, the builder's context
/// `build`'s; or the first reason code can't move the dialog, such as a
/// change of the view's state or a read of its `context` or `mounted`.
class _DialogCapture extends RecursiveAstVisitor<void> {
  /// Reads [dialog], in a unit [finder] reads, built by a builder taking
  /// [parameters], its context first.
  _DialogCapture(this.finder, this.dialog, this._parameters);

  /// The name of `build`'s context, which the builder's becomes.
  static const String contextName = 'context';

  /// Flutter's base class of a widget's state.
  static const String _stateClass = 'State';

  /// The `State` getter of the widget it belongs to.
  static const String _widgetGetter = 'widget';

  /// Names a field of the new widget can't take.
  static const Set<String> _reservedNames = {'build', contextName, 'key'};

  /// Added to a field name that is a keyword or reserved.
  static const String _nameSuffix = 'Value';

  /// Why a dialog changing the view's state can't move.
  static const String _changesState =
      'No automatic fix: it changes the view\'s state.';

  /// Reads the unit holding the dialog.
  final _DialogFinder finder;

  /// The widget the builder returns.
  final Expression dialog;

  /// The builder's parameters: its context first.
  final List<Element> _parameters;

  /// The values the dialog reads from the view, by field name.
  final Map<String, _Capture> captures = {};

  /// Replacements in the dialog's code, by offset in its unit: the last
  /// one made at an offset wins.
  final Map<int, TextEdit> replacements = {};

  /// The types the fields name, which the new file imports.
  final List<Element> typeElements = [];

  /// Why code can't move the dialog; null while it can.
  String? refusal;

  @override
  void visitComment(Comment node) {
    // Doc comment references need nothing
  }

  @override
  void visitNamedType(NamedType node) {
    super.visitNamedType(node);
    final element = node.element;
    if (element is TypeParameterElement && !_isInside(element)) {
      refuse('No automatic fix: it names the type parameter ${node.name}.');
    } else if (element != null && _isTheView(element)) {
      refuseDeclared(node.name.lexeme);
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
      if (node.name != contextName) _replace(node, contextName);
      return;
    }
    if (index > 0) {
      refuse('No automatic fix: it reads the builder\'s ${node.name}.');
      return;
    }
    if (_isInside(element)) return;
    final enclosing = element.enclosingElement;
    switch (element) {
      case LocalVariableElement() ||
          FormalParameterElement() ||
          LocalFunctionElement():
        if (_isWritten(node)) return refuse(_changesState);
        _capture(node.name, _typeOf(element), node.name, node);
      // Read without a target, a member is the view's own, its
      // extension's included
      case _
          when enclosing is InterfaceElement || enclosing is ExtensionElement:
        _member(node, element, enclosing!);
      case _ when _isTheView(element):
        refuseDeclared(node.name);
    }
  }

  @override
  void visitSuperExpression(SuperExpression node) =>
      refuse('No automatic fix: it calls the view\'s super class.');

  @override
  void visitThisExpression(ThisExpression node) {
    final parent = node.parent;
    final isMember =
        (parent is PropertyAccess && parent.target == node) ||
        (parent is MethodInvocation && parent.target == node);
    if (!isMember) refuse('No automatic fix: it passes the view on.');
  }

  /// Records why code can't move the dialog, the first reason found.
  void refuse(String why) => refusal ??= why;

  /// Refuses a dialog naming [name], declared in the view.
  void refuseDeclared(String name) => refuse(
    Identifier.isPrivateName(name)
        ? 'No automatic fix: it uses $name, private to the view.'
        : 'No automatic fix: it uses $name, declared in the view.',
  );

  /// The source of [type], recording the classes it names; null when it
  /// names one the new file can't import.
  String? _typeSource(DartType type) {
    final elements = <Element>[];
    if (!_typeElementsOf(type, elements)) return null;
    for (final element in elements) {
      if (_isTheView(element) || element.isPrivate) return null;
    }
    typeElements.addAll(elements);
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
      refuse(
        'No automatic fix: the type of $argument, '
        '${type.getDisplayString()}, can\'t be named in its own file.',
      );
      return null;
    }
    if (captures[field] case final other? when other.argument != argument) {
      refuse(
        'No automatic fix: ${other.argument} and $argument would share '
        'the name $field.',
      );
      return null;
    }
    captures[field] = _Capture(field, source, argument);
    final range = replaced ?? node;
    if (range.toSource() != field) _replace(range, field);
    return field;
  }

  /// Whether [element] is declared in the dialog's own code.
  bool _isInside(Element element) {
    final fragment = element.firstFragment;
    final offset = fragment.nameOffset ?? fragment.offset;
    return fragment.libraryFragment?.source.fullName == finder.unit.path &&
        offset >= dialog.offset &&
        offset < dialog.end;
  }

  /// Whether [element] is declared in the view's library.
  bool _isTheView(Element element) =>
      element.library == finder.library.element &&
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
      refuse('No automatic fix: it reads the view\'s ${node.name}.');
    } else if (_isWritten(node) || element is SetterElement) {
      refuse(_changesState);
    } else if (element is MethodElement) {
      if (element.typeParameters.isNotEmpty) {
        refuse('No automatic fix: it calls the generic method ${node.name}.');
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

  /// Replaces [node]'s code in the dialog by [text].
  void _replace(AstNode node, String text) =>
      replacements[node.offset] = TextEdit(node.offset, node.length, text);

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
          refuse('No automatic fix: it calls widget.${methodName.name}.');
          return;
        }
        final argument = '$_widgetGetter.${methodName.name}';
        // `widget.x(…)` calls the field `x(…)`
        if (_capture(methodName.name, type, argument, node) case final field?) {
          replacements[node.offset] = TextEdit.range(
            node.offset,
            methodName.end,
            field,
          );
        }
      default:
        refuse('No automatic fix: it passes the view\'s widget on.');
    }
  }
}
