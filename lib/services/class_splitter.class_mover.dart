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
          'Can\'t move ${element.name}: other files use its State, '
          '${state.namePart.typeName.lexeme}, which goes with it; '
          'move the two together',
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
    final declaration = group.first as ClassDeclaration;
    final moved = declaration.declaredFragment!.element;
    final libraryElement = library.element;
    final rootPath = libraryElement.firstFragment.source.fullName;
    final directory = p.dirname(unit.path);
    final inner = [
      for (final member in group) ...DartReferenceCollector.collect(member),
    ];
    final outer = [
      for (final libraryUnit in library.units)
        ...DartReferenceCollector.collect(
          libraryUnit.unit,
          skip: group.toSet(),
        ),
    ];

    bool isMoving(Element top) =>
        top == moved ||
        (top.library == libraryElement &&
            group.contains(_declarationOf(unit, top)));

    bool isOwnPrivate(DartReference r) =>
        r.top.library == libraryElement &&
        !isMoving(r.top) &&
        (r.top.isPrivate || r.element.isPrivate);

    // Imports the moved class resolves names through, by unit
    final needed = <(ResolvedUnitResult, ImportDirective)>[];
    var tangled =
        inner.any(isOwnPrivate) ||
        outer.any((r) => isMoving(r.top) && r.element.isPrivate);
    for (final reference in inner) {
      if (!reference.needsImport ||
          reference.top.library == libraryElement ||
          reference.top.library?.uri == ImportScope.dartCore) {
        continue;
      }
      final provider = ImportScope.providing(library, reference);
      if (provider == null) {
        // Can't tell which import brings the name in: keep library scope
        tangled = true;
      } else if (!needed.contains(provider)) {
        needed.add(provider);
      }
    }

    // The class's file and the library importing each other would be a
    // cycle fCheck's Layers check reports: a part file needs no import
    final usesLibrary = inner.any(
      (r) =>
          r.needsImport && r.top.library == libraryElement && !isMoving(r.top),
    );
    final usedByLibrary = outer.any((r) => r.top == moved);
    if (usesLibrary && usedByLibrary) tangled = true;

    final stem = fileStemFor(declaration);
    final newPath = tangled
        ? p.join(
            directory,
            '${p.basenameWithoutExtension(unit.path)}.$stem.dart',
          )
        : p.join(directory, '$stem.dart');
    if (_plan.changed.containsKey(newPath) || File(newPath).existsSync()) {
      throw ClassSplitException(
        'Can\'t move ${moved.name}: ${p.basename(newPath)} already exists',
      );
    }

    final ranges = [
      for (final member in group) _SourceRanges.declarationRange(unit, member),
    ]..sort((a, b) => a.offset.compareTo(b.offset));
    final classText = [
      for (final range in ranges)
        unit.content.substring(range.offset, range.end).trim(),
    ].join('\n\n');
    final removals = <String, List<_Removal>>{unit.path: ranges};
    // Directive lines to add to each file, placed by [withDirective]
    final insertions = <String, List<String>>{};
    void insert(String path, String line) =>
        insertions.putIfAbsent(path, () => []).add(line);

    final String newContent;
    if (tangled) {
      newContent =
          "part of '${relativeUriOf(rootPath, from: newPath)}';\n\n$classText\n";
      insert(rootPath, "part '${relativeUriOf(newPath, from: rootPath)}';");
    } else {
      final header = [
        for (final (neededUnit, directive) in needed)
          ImportScope.directiveFor(neededUnit, directive, newPath),
        if (usesLibrary) "import '${relativeUriOf(rootPath, from: newPath)}';",
      ]..sort(compareDirectiveLines);
      newContent = [
        if (header.isNotEmpty) '${header.join('\n')}\n',
        '$classText\n',
      ].join('\n');

      if (usedByLibrary) {
        insert(rootPath, "import '${relativeUriOf(newPath, from: rootPath)}';");
      }
      // Imports only the moved class used are no longer needed here
      for (final (neededUnit, directive) in needed) {
        final stillUsed = outer.any(
          (r) => r.needsImport && ImportScope.provides(directive, r),
        );
        if (!stillUsed) {
          removals
              .putIfAbsent(neededUnit.path, () => [])
              .add(_SourceRanges.lineRange(neededUnit.content, directive));
        }
      }
      await _DependentUpdater(_plan)
          .update(libraryElement, moved, rootPath, newPath, removals, insert);
    }

    final edited = {...removals.keys, ...insertions.keys};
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
          removals[path] ?? const [],
          insertions[path] ?? const [],
        ),
      );
    }
    _plan.created.add(newPath);
    _plan.write(newPath, newContent);
    await _plan.analysis.applyChanges();
  }
}
