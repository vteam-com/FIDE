part of 'class_splitter.dart';

/// Points the libraries using a class a [_SplitPlan] moves at the file it
/// moves to.
class _DependentUpdater {
  /// Creates the step reading [_plan]'s files.
  _DependentUpdater(this._plan);

  final _SplitPlan _plan;

  /// Points every other library using [moved] through [rootPath] at
  /// [newPath]: importers get a matching import (dropping the old one once
  /// unused) and libraries re-exporting the file also export the new one;
  /// adds to [removals] the ranges each file loses and passes [insert] the
  /// directive lines each gains.
  Future<void> update(
    LibraryElement libraryElement,
    ClassElement moved,
    String rootPath,
    String newPath,
    Map<String, List<TextEdit>> removals,
    void Function(String, String) insert,
  ) async {
    final rootName = p.basename(rootPath);
    final visited = <String>{
      for (final fragment in libraryElement.fragments) fragment.source.fullName,
    };
    // Files created by earlier moves may use the class too
    for (final path in {..._plan.dartFiles, ..._plan.created}) {
      if (visited.contains(path) || _plan.merged.containsKey(path)) continue;
      final content = _plan.textOf(path);
      if (!content.contains(rootName) && !content.contains(moved.name!)) {
        continue;
      }
      final library = await _plan.libraryContaining(path);
      for (final unit in library.units) {
        visited.add(unit.path);
      }

      final references = [
        for (final unit in library.units)
          ...DartReferenceCollector.collect(unit.unit),
      ];
      final usesMoved = references.any((r) => r.top == moved);
      for (final unit in library.units) {
        for (final directive in unit.unit.directives) {
          final NamespaceDirective namespaceDirective;
          final LibraryElement? target;
          switch (directive) {
            case ImportDirective(:final libraryImport?) when usesMoved:
              namespaceDirective = directive;
              target = libraryImport.importedLibrary;
            case ExportDirective(:final libraryExport?):
              namespaceDirective = directive;
              target = libraryExport.exportedLibrary;
            default:
              continue;
          }
          if (target != libraryElement ||
              !ImportScope.namespaceHas(namespaceDirective, moved)) {
            continue;
          }
          final uri = _siblingUri(
            namespaceDirective.uri.stringValue!,
            rootPath,
            newPath,
          );
          if (namespaceDirective is ImportDirective) {
            final importDirective = namespaceDirective;
            final prefix = importDirective.prefix?.name;
            insert(
              unit.path,
              "import '$uri'${prefix == null ? '' : ' as $prefix'};",
            );
            final left = references.where((r) => r.top != moved);
            if (!ImportScope.usedBy(importDirective, left)) {
              removals
                  .putIfAbsent(unit.path, () => [])
                  .add(
                    TextEdit.wholeLines(
                      unit.content,
                      importDirective.offset,
                      importDirective.end,
                    ),
                  );
            }
          } else {
            insert(unit.path, "export '$uri';");
          }
        }
      }
    }
  }

  /// [uri], which names [rootPath], re-pointed at [newPath].
  static String _siblingUri(String uri, String rootPath, String newPath) =>
      p.posix.normalize(
        p.posix.join(
          p.posix.dirname(uri),
          relativeUriOf(newPath, from: rootPath),
        ),
      );
}
