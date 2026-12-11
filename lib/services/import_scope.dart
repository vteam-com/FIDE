import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/services/dart_references.dart';
import 'package:path/path.dart' as p;

/// Which import directive of a resolved library brings a name into scope,
/// and how to write it for another file: what code moving out of a file
/// (Split Classes, Extract Dialog) must import where it goes.
class ImportScope {
  const ImportScope._();

  /// Key of the `dart:core` library, which every file imports implicitly.
  static final Uri dartCore = Uri.parse('dart:core');

  /// The import of [library] that [reference] resolves through, with the
  /// unit declaring it, or null when none does.
  static (ResolvedUnitResult, ImportDirective)? providing(
    ResolvedLibraryResult library,
    DartReference reference,
  ) {
    for (final unit in library.units) {
      for (final directive in unit.unit.directives) {
        if (directive is ImportDirective && provides(directive, reference)) {
          return (unit, directive);
        }
      }
    }
    return null;
  }

  /// Whether [directive] brings [reference]'s declaration into scope under
  /// the prefix it was written with.
  static bool provides(ImportDirective directive, DartReference reference) {
    return directive.prefix?.name == reference.prefix &&
        namespaceHas(directive, reference.top);
  }

  /// Whether any of [references] needing an import resolves through
  /// [directive].
  static bool usedBy(
    ImportDirective directive,
    Iterable<DartReference> references,
  ) => references.any(
    (reference) => reference.needsImport && provides(directive, reference),
  );

  /// Those of [directives] none of [remaining], the references left once
  /// some code goes, resolves through: the imports that code alone used.
  static Iterable<ImportDirective> unusedAfter(
    Iterable<ImportDirective> directives,
    Iterable<DartReference> remaining,
  ) => directives.where((directive) => !usedBy(directive, remaining));

  /// Whether [directive]'s namespace includes [element].
  static bool namespaceHas(NamespaceDirective directive, Element element) {
    final namespace = switch (directive) {
      ImportDirective(:final libraryImport) => libraryImport?.namespace,
      ExportDirective(:final libraryExport) =>
        libraryExport != null && _exportShows(libraryExport, element.name)
            ? libraryExport.exportedLibrary?.exportNamespace
            : null,
    };
    return namespace != null && defines(namespace.definedNames2, element);
  }

  /// [directive]'s source as written for the file at [newPath], with a
  /// relative URI re-pointed from its own unit's folder.
  static String directiveFor(
    ResolvedUnitResult unit,
    ImportDirective directive,
    String newPath,
  ) {
    final source = unit.content.substring(directive.offset, directive.end);
    final uri = directive.uri.stringValue!;
    if (Uri.parse(uri).hasScheme) return source;
    final target = p.normalize(p.join(p.dirname(unit.path), uri));
    final start = directive.uri.offset - directive.offset;
    return source.replaceRange(
      start,
      start + directive.uri.length,
      "'${relativeUriOf(target, from: newPath)}'",
    );
  }

  /// Whether [export]'s `show` and `hide` combinators let [name] through.
  static bool _exportShows(LibraryExport export, String? name) {
    return export.combinators.every(
      (combinator) => switch (combinator) {
        ShowElementCombinator(:final shownNames) => shownNames.contains(name),
        HideElementCombinator(:final hiddenNames) => !hiddenNames.contains(
          name,
        ),
      },
    );
  }
}
