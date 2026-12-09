part of 'class_splitter.dart';

/// Removes every reach into the `State`s of the widgets a [_SplitPlan]'s
/// file declares from the project's tests, through [_TestCleaner] and
/// [_PureMethods].
class _StateTestCleaning {
  /// Creates the step filling [_plan].
  _StateTestCleaning(this._plan);

  final _SplitPlan _plan;

  /// Removes every reach into the `State`s of the widgets the plan's file
  /// declares from the project's tests, outside `lib`, as a widget's
  /// `State` is private to its widget (see [_TestCleaner]); first moves out
  /// of each `State` the methods tests call that use nothing of it (see
  /// [_PureMethods]), so the tests call them directly. A `State` an
  /// `// ignore: fcheck_widget_state` comment leaves alone is kept.
  Future<void> clean() async {
    final filePath = _plan.filePath;
    final lib = p.join(_plan.projectPath, ProjectPaths.libFolder);
    final unit = _SplitPlan.unitAt(
      await _plan.libraryContaining(filePath),
      filePath,
    );
    // Each State by name, with its widget's, which a test may name alone
    final names = {
      for (final declaration
          in unit.unit.declarations.whereType<ClassDeclaration>())
        if (WidgetStates.widgetOf(declaration.declaredFragment!.element)
            case final widget? when !_SplitPlan.isLeftAlone(unit, declaration))
          declaration.namePart.typeName.lexeme: widget.name!,
    };
    for (final MapEntry(key: name, value: widget) in names.entries) {
      final tests = [
        for (final path in _plan.dartFiles)
          if (!p.isWithin(lib, path) &&
              (_plan.textOf(path).contains(name) ||
                  _plan.textOf(path).contains(widget)))
            path,
      ];
      // Resolved again after each change, as are their elements
      Future<InterfaceElement> stateNow() async =>
          (await _plan.libraryContaining(filePath)).element.getClass(name)!;

      final called = <String>{};
      for (final path in tests) {
        final state = await stateNow();
        for (final test in (await _plan.libraryContaining(path)).units) {
          called.addAll(_TestCleaner(test, state).calledMethods());
        }
      }
      final movedOut = called.isEmpty
          ? const <String>{}
          : await _moveOutPure(name, called);

      for (final path in tests) {
        final state = await stateNow();
        for (final test in (await _plan.libraryContaining(path)).units) {
          final (:removals, :statements) = _TestCleaner(
            test,
            state,
            movedOut: movedOut,
          ).plan();
          if (removals.isEmpty) continue;
          await _plan.recordBaseline(test.path);
          _plan.write(
            test.path,
            TextOffsets.applyEdits(test.content, {
              for (final removal in removals)
                removal.offset: (removal.end - removal.offset, ''),
            }),
          );
          _plan.cleanedTests.update(
            test.path,
            (count) => count + statements,
            ifAbsent: () => statements,
          );
          await _plan.analysis.applyChanges();
        }
      }
    }
  }

  /// Moves out of the `State` named [name], declared in the plan's file,
  /// the methods among [called] that use nothing of it, as top-level
  /// functions (see [_PureMethods]); returns those it moved.
  Future<Set<String>> _moveOutPure(String name, Set<String> called) async {
    final filePath = _plan.filePath;
    final unit = _SplitPlan.unitAt(
      await _plan.libraryContaining(filePath),
      filePath,
    );
    final state = unit.unit.declarations
        .whereType<ClassDeclaration>()
        .firstWhere(
          (declaration) => declaration.namePart.typeName.lexeme == name,
        );
    final (:moved, :edits) = _PureMethods(unit, state).plan(called);
    if (moved.isEmpty) return moved;
    await _plan.recordBaseline(unit.path);
    _plan.write(unit.path, TextOffsets.applyEdits(unit.content, edits));
    _plan.movedOut[name] = [...?_plan.movedOut[name], ...moved];
    await _plan.analysis.applyChanges();
    return moved;
  }
}
