part of 'file_layout_analyzer.dart';

/// What the libraries of a project do, which places their files: whether
/// each reads app state, or is plain Dart, itself or through the project
/// files it imports.
class _FileTraits {
  /// Reads the traits of [libraries], by absolute path, telling widgets
  /// from other classes with [kinds].
  _FileTraits(Map<String, _Library> libraries, _Kinds kinds)
    : _readingState = _tainted(
        libraries,
        (library) => library.externalUris.any(_isStatePackage),
      ),
      _notPlainDart = _tainted(
        libraries,
        (library) =>
            library.hasAsync ||
            library.externalUris.any((uri) => !_isPlainDart(uri)) ||
            library.classes.any(kinds.isWidgetOrState),
      );

  /// The libraries reading app state, by path.
  final Set<String> _readingState;

  /// The libraries that aren't plain Dart, by path.
  final Set<String> _notPlainDart;

  /// Whether the library at [path] reads app state.
  bool readsState(String path) => _readingState.contains(path);

  /// Whether the library at [path] is plain Dart.
  bool isPlainDart(String path) => !_notPlainDart.contains(path);

  /// Whether [declaration] is a type holding data: an enum, an extension
  /// type, or a class with instance fields, or with no members besides
  /// its constructors (a sealed base, a primary constructor's class); an
  /// interface of methods only is behavior, not data.
  static bool isModelType(CompilationUnitMember declaration) =>
      switch (declaration) {
        EnumDeclaration() || ExtensionTypeDeclaration() => true,
        ClassDeclaration(body: ClassBody(:final members)) =>
          members.any(
                (member) => member is FieldDeclaration && !member.isStatic,
              ) ||
              members.every((member) => member is ConstructorDeclaration),
        _ => false,
      };

  /// Whether [declaration] only groups static members, as constants and
  /// helpers do.
  static bool isNamespace(ClassDeclaration declaration) {
    final members = declaration.body.members;
    final isStatic = [
      for (final member in members)
        if (member
            case FieldDeclaration(:final isStatic) ||
                MethodDeclaration(:final isStatic))
          isStatic,
    ];
    return isStatic.isNotEmpty && isStatic.every((each) => each);
  }

  /// Whether [declaration] is a notifier, holding state for listeners.
  static bool isNotifier(ClassDeclaration declaration) => [
    ?declaration.extendsClause?.superclass,
    ...?declaration.withClause?.mixinTypes,
    ...?declaration.implementsClause?.interfaces,
  ].any((type) => CodeTaxonomy.notifiers.contains(type.name.lexeme));

  /// Whether the library at [uri] is plain Dart.
  static bool _isPlainDart(String uri) =>
      uri == CodeTaxonomy.flutterFoundation ||
      CodeTaxonomy.plainDartLibraries.contains(uri) ||
      CodeTaxonomy.plainDartPackages.contains(packageOfUri(uri));

  /// Whether the library at [uri] is a state management package's.
  static bool _isStatePackage(String uri) =>
      CodeTaxonomy.statePackages.contains(packageOfUri(uri));

  /// The paths of [libraries] that [isTainted] accepts, or that import or
  /// export one of them or a project file not read, at any depth.
  static Set<String> _tainted(
    Map<String, _Library> libraries,
    bool Function(_Library library) isTainted,
  ) {
    final importers = <String, List<String>>{};
    for (final MapEntry(key: path, value: library) in libraries.entries) {
      for (final dependency in library.dependencies) {
        importers.putIfAbsent(dependency, () => []).add(path);
      }
    }
    final tainted = {
      for (final MapEntry(key: path, value: library) in libraries.entries)
        if (isTainted(library) ||
            library.dependencies.any((d) => !libraries.containsKey(d)))
          path,
    };
    final pending = [...tainted];
    while (pending.isNotEmpty) {
      for (final importer in importers[pending.removeLast()] ?? const []) {
        if (tainted.add(importer)) pending.add(importer);
      }
    }
    return tainted;
  }
}
