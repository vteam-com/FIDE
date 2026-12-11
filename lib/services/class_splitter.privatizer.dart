part of 'class_splitter.dart';

/// Makes the public widget `State`s no other library uses private, into a
/// [_SplitPlan].
class _Privatizer {
  /// Creates the step filling [_plan].
  _Privatizer(this._plan);

  /// The annotation saying a declaration is public only for tests.
  static const String _forTesting = 'visibleForTesting';

  /// The method of a stateful widget making its `State`.
  static const String _createState = 'createState';

  final _SplitPlan _plan;

  /// The next of [states], a unit's public widget `State`s, to make
  /// private, as no library but [library] uses it; null when each is
  /// [settled], or found to be and added there, as another library uses
  /// it.
  Future<ClassDeclaration?> nextPrivatizable(
    ResolvedLibraryResult library,
    List<ClassDeclaration> states,
    Set<String> settled,
  ) async {
    for (final state in states) {
      final name = state.namePart.typeName.lexeme;
      if (settled.contains(name)) continue;
      if ((await _usersOf(library, state.declaredFragment!.element)).isEmpty) {
        return state;
      }
      settled.add(name);
    }
    return null;
  }

  /// Makes [state], a widget's public `State` only [library] uses,
  /// private: `_FooState` wherever the library names it, its own doc
  /// comment included, without the `@visibleForTesting` it no longer
  /// needs, its widget's `createState` declaring its base, `State<Foo>`.
  Future<void> privatize(
    ResolvedLibraryResult library,
    ClassDeclaration state,
  ) async {
    final element = state.declaredFragment!.element;
    final name = element.name!;
    final privateName = WidgetStates.privateNameOf(name);
    if (library.element.getClass(privateName) != null) {
      throw ClassSplitException(
        'Can\'t make $name private: the library has a $privateName already',
      );
    }
    final declared = state.namePart.typeName.offset;
    final base = state.extendsClause!.superclass.toSource();
    for (final unit in library.units) {
      // A widget's `createState` declares the `State`'s base, as Flutter's
      // do, so the widget's API names no private type
      final returnTypes = [
        for (final method in _MethodFinder.of(unit.unit, _createState))
          if (method.returnType case final NamedType type
              when type.element == element)
            type,
      ];
      final offsets = {
        for (final use in NameUses.usesOf(element, unit, renaming: true))
          if (!returnTypes.any(
            (type) => type.offset <= use.offset && use.offset < type.end,
          ))
            use.offset,
        if (state.root == unit.unit) declared,
      };
      if (offsets.isEmpty && returnTypes.isEmpty) continue;
      await _plan.recordBaseline(unit.path);
      _plan.write(
        unit.path,
        TextEdit.applyAll(unit.content, [
          for (final offset in offsets)
            TextEdit(offset, name.length, privateName),
          for (final type in returnTypes)
            TextEdit(type.offset, type.length, base),
          // Private, it needs no mark of being public for tests
          if (state.root == unit.unit)
            for (final annotation in state.metadata)
              if (_isForTesting(annotation))
                TextEdit.remove(
                  annotation.offset,
                  annotation.endToken.next!.offset,
                ),
          // Its own doc comment names it as it is now called
          if (state.root == unit.unit)
            for (final token
                in state.documentationComment?.tokens ?? const <Token>[])
              for (final match in RegExp(
                '\\b${RegExp.escape(name)}\\b',
              ).allMatches(token.lexeme))
                TextEdit(token.offset + match.start, name.length, privateName),
        ]),
      );
    }
    _plan.privatized.add(name);
    await _plan.analysis.applyChanges();
  }

  /// Whether [annotation] is `@visibleForTesting`, prefixed or not.
  static bool _isForTesting(Annotation annotation) =>
      annotation.name.name.split('.').last == _forTesting;

  /// The libraries other than [library] using [element], by the path of
  /// the file defining each.
  Future<Set<String>> _usersOf(
    ResolvedLibraryResult library,
    ClassElement element,
  ) async {
    final own = {
      for (final fragment in library.element.fragments)
        fragment.source.fullName,
    };
    final name = element.name!;
    final users = <String>{};
    for (final path in {..._plan.dartFiles, ..._plan.created}) {
      if (own.contains(path) ||
          _plan.merged.containsKey(path) ||
          !_plan.textOf(path).contains(name)) {
        continue;
      }
      final other = await _plan.libraryContaining(path);
      for (final unit in other.units) {
        own.add(unit.path);
      }
      if (other.units.any(
        (unit) =>
            DartReferenceCollector.collect(unit.unit)
                .any((reference) => reference.top == element),
      )) {
        users.add(other.units.first.path);
      }
    }
    return users;
  }
}
