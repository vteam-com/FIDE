part of 'class_splitter.dart';

/// One move of [_ClassMover]: a class followed by the private declarations
/// only it uses, leaving [unit], a unit of [library], with the references
/// it makes and receives, and the edits the move takes.
class _GroupMove {
  /// Creates the move of [group] out of [unit], a unit of [library].
  _GroupMove(this.library, this.unit, this.group);

  /// The library [group] leaves.
  final ResolvedLibraryResult library;

  /// The unit of [library] declaring [group].
  final ResolvedUnitResult unit;

  /// The class moving, followed by the private declarations only it uses.
  final List<CompilationUnitMember> group;

  /// Imports the moved class resolves names through, by unit.
  final List<(ResolvedUnitResult, ImportDirective)> needed = [];

  /// Ranges to remove from each file, by path.
  late final Map<String, List<TextEdit>> removals = {
    unit.path: [..._ranges],
  };

  /// Directive lines to add to each file, by path.
  final Map<String, List<String>> insertions = {};

  /// Whether the class must stay in the library's scope, as a part file.
  bool tangled = false;

  /// Whether the class uses the library it leaves.
  late final bool usesLibrary = inner.any(
    (r) => r.needsImport && r.top.library == libraryElement && !isMoving(r.top),
  );

  /// Whether the library it leaves uses the class.
  late final bool usedByLibrary = outer.any((r) => r.top == moved);

  /// The class moving.
  late final ClassDeclaration declaration = group.first as ClassDeclaration;

  /// The element of [declaration].
  late final ClassElement moved = declaration.declaredFragment!.element;

  /// The library's element.
  LibraryElement get libraryElement => library.element;

  /// Path of the library's defining file.
  late final String rootPath = libraryElement.firstFragment.source.fullName;

  /// References made by [group].
  late final List<DartReference> inner = [
    for (final member in group) ...DartReferenceCollector.collect(member),
  ];

  /// References made by the rest of the library.
  late final List<DartReference> outer = [
    for (final libraryUnit in library.units)
      ...DartReferenceCollector.collect(libraryUnit.unit, skip: group.toSet()),
  ];

  /// Source ranges of [group]'s declarations, in source order.
  late final List<TextEdit> _ranges = [
    for (final member in group) _SourceRanges.declarationRange(unit, member),
  ]..sort((a, b) => a.offset.compareTo(b.offset));

  /// The text of [group], its declarations apart by a blank line.
  late final String classText = [
    for (final range in _ranges)
      unit.content.substring(range.offset, range.end).trim(),
  ].join('\n\n');

  /// Whether [top] is one of the declarations moving.
  bool isMoving(Element top) =>
      top == moved ||
      (top.library == libraryElement &&
          group.contains(_ClassMover._declarationOf(unit, top)));

  /// Whether [r] names a private declaration of the library staying there.
  bool _isOwnPrivate(DartReference r) =>
      r.top.library == libraryElement &&
      !isMoving(r.top) &&
      (r.top.isPrivate || r.element.isPrivate);

  /// Adds [line] to the directives to insert into [path].
  void insert(String path, String line) =>
      insertions.putIfAbsent(path, () => []).add(line);

  /// Finds the imports the class needs and whether it is [tangled] with
  /// the library it leaves.
  void resolveScope() {
    tangled =
        inner.any(_isOwnPrivate) ||
        outer.any((r) => isMoving(r.top) && r.element.isPrivate);
    _collectNeededImports();
    // The class's file and the library importing each other would be a
    // cycle fCheck's Layers check reports: a part file needs no import
    if (usesLibrary && usedByLibrary) tangled = true;
  }

  /// Fills [needed] with the imports [inner] resolves names through.
  void _collectNeededImports() {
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
  }

  /// Path of the file the class moves to: a part file when [tangled].
  String get newPath {
    final directory = p.dirname(unit.path);
    final stem = _ClassMover.fileStemFor(declaration);
    return tangled
        ? p.join(
            directory,
            '${p.basenameWithoutExtension(unit.path)}.$stem.dart',
          )
        : p.join(directory, '$stem.dart');
  }

  /// Content of the part file at [path], and the root's `part` directive.
  String asPart(String path) {
    insert(rootPath, "part '${relativeUriOf(path, from: rootPath)}';");
    return "part of '${relativeUriOf(rootPath, from: path)}';\n\n$classText\n";
  }

  /// Content of the library at [path], its imports first, with the root's
  /// import of it and the removal of the imports only the class used.
  String asLibrary(String path) {
    final header = [
      for (final (neededUnit, directive) in needed)
        ImportScope.directiveFor(neededUnit, directive, path),
      if (usesLibrary) importDirective(relativeUriOf(rootPath, from: path)),
    ]..sort(compareDirectiveLines);
    if (usedByLibrary) {
      insert(rootPath, importDirective(relativeUriOf(path, from: rootPath)));
    }
    _dropUnusedImports();
    return [
      if (header.isNotEmpty) '${header.join('\n')}\n',
      '$classText\n',
    ].join('\n');
  }

  /// Removes the imports only the moved class used.
  void _dropUnusedImports() {
    for (final (neededUnit, directive) in needed) {
      if (!ImportScope.usedBy(directive, outer)) {
        removals
            .putIfAbsent(neededUnit.path, () => [])
            .add(
              TextEdit.wholeLines(
                neededUnit.content,
                directive.offset,
                directive.end,
              ),
            );
      }
    }
  }
}
