part of 'class_splitter.dart';

/// Moves a public class out of a [_SplitPlan]'s file, with the private
/// declarations only it uses, into a file of its own, or a part file when
/// it is tangled with the library it leaves.
class _ClassMover {
  /// Creates the step filling [_plan].
  _ClassMover(this._plan);

  final _SplitPlan _plan;

  /// `snake_case` file stem for [declaration]'s class.
  static String fileStemFor(ClassDeclaration declaration) =>
      ProjectName.normalize(declaration.namePart.typeName.lexeme)!;

  /// Throws when [widget], about to leave its file, has one of [states],
  /// public as another library uses it, which would have to go with it.
  static void checkNoSharedState(
    ClassDeclaration widget,
    List<ClassDeclaration> states,
  ) {
    final element = widget.declaredFragment!.element;
    for (final state in states) {
      if (WidgetStates.widgetOf(state.declaredFragment!.element) == element) {
        throw ClassSplitException(
          QualityStrings.cantMoveClass(
            '${element.name}',
            QualityStrings.stateGoesWithIt(state.namePart.typeName.lexeme),
          ),
        );
      }
    }
  }

  /// Moves [declaration], with the private declarations only it uses, out
  /// of [unit], a unit of [library].
  Future<void> move(
    ResolvedLibraryResult library,
    ResolvedUnitResult unit,
    ClassDeclaration declaration,
  ) => _moveGroup(library, unit, [
    declaration,
    ..._privateHelpersOf(library, unit, declaration),
  ]);

  /// Private declarations of [unit] that only [declaration] uses, directly
  /// or through each other, in source order, so they can leave the library
  /// with it; empty when the rest of the library uses any of them too.
  static List<CompilationUnitMember> _privateHelpersOf(
    ResolvedLibraryResult library,
    ResolvedUnitResult unit,
    ClassDeclaration declaration,
  ) {
    final group = <CompilationUnitMember>{declaration};
    final pending = <CompilationUnitMember>[declaration];
    while (pending.isNotEmpty) {
      for (final reference in DartReferenceCollector.collect(
        pending.removeLast(),
      )) {
        if (reference.top.library != library.element ||
            !reference.top.isPrivate) {
          continue;
        }
        final helper = _declarationOf(unit, reference.top);
        // Declared in another part of the library: it has to stay
        if (helper == null) return const [];
        if (group.add(helper)) pending.add(helper);
      }
    }
    final usedOutside =
        [
          for (final libraryUnit in library.units)
            ...DartReferenceCollector.collect(libraryUnit.unit, skip: group),
        ].any(
          (r) => r.top.isPrivate && group.contains(_declarationOf(unit, r.top)),
        );
    if (usedOutside) return const [];
    return group.skip(1).toList()..sort((a, b) => a.offset.compareTo(b.offset));
  }

  /// The top-level declaration of [unit] declaring [element], or null when
  /// another unit declares it or it has no name to locate it by.
  static CompilationUnitMember? _declarationOf(
    ResolvedUnitResult unit,
    Element element,
  ) {
    final declared = switch (element) {
      PropertyAccessorElement(isOriginVariable: true, :final variable) =>
        variable,
      _ => element,
    };
    final fragment = declared.firstFragment;
    final offset = fragment.nameOffset;
    if (offset == null ||
        fragment.libraryFragment?.source.fullName != unit.path) {
      return null;
    }
    return unit.unit.declarations
        .where((d) => d.offset <= offset && offset < d.end)
        .firstOrNull;
  }

  /// Moves [group], a class followed by the private declarations only it
  /// uses, out of [unit], a unit of [library].
  Future<void> _moveGroup(
    ResolvedLibraryResult library,
    ResolvedUnitResult unit,
    List<CompilationUnitMember> group,
  ) async {
    final move = _GroupMove(library, unit, group)..resolveScope();
    final newPath = move.newPath;
    if (_plan.changed.containsKey(newPath) || File(newPath).existsSync()) {
      throw ClassSplitException(
        QualityStrings.cantMoveClass(
          '${move.moved.name}',
          AppStrings.alreadyExists(p.basename(newPath)),
        ),
      );
    }
    final String newContent;
    if (move.tangled) {
      newContent = move.asPart(newPath);
    } else {
      newContent = move.asLibrary(newPath);
      await _DependentUpdater(_plan).update(
        move.libraryElement,
        move.moved,
        move.rootPath,
        newPath,
        move.removals,
        move.insert,
      );
    }
    await _write(move, newPath, newContent);
  }

  /// Writes [move]'s edits to the files it changes and [newContent] to
  /// [newPath], recording each file's errors before.
  Future<void> _write(
    _GroupMove move,
    String newPath,
    String newContent,
  ) async {
    final edited = {...move.removals.keys, ...move.insertions.keys};
    // Read errors while the session still matches the files
    for (final path in edited) {
      await _plan.recordBaseline(path);
    }
    _plan.baselineErrors[newPath] = 0;
    for (final path in edited) {
      _plan.write(
        path,
        _SourceRanges.edited(
          _plan.textOf(path),
          move.removals[path] ?? const [],
          move.insertions[path] ?? const [],
        ),
      );
    }
    _plan.created.add(newPath);
    _plan.write(newPath, newContent);
    await _plan.analysis.applyChanges();
  }
}
