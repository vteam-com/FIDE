import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/resolved_units.dart';

/// Ends the ambiguous imports a migration leaves: once `dart fix` imports
/// the library replacing a deprecated class, such as `material_ui`'s
/// `GlobalMaterialLocalizations`, the import that brought the deprecated
/// class, such as `flutter_localizations`, still brings it too, and the
/// name is defined twice. The import bringing the deprecated element
/// hides that name, so the file uses the element the deprecation points to.
abstract final class DeprecatedImportHider {
  /// The analyzer's code of a name two imports define.
  static const String ambiguousImport = 'ambiguous_import';

  /// The new text of each file among [paths], resolved by [units], whose
  /// imports define a name twice, one of them deprecated: that import
  /// hides the name. Files with nothing to hide are left out.
  static Future<Map<String, String>> fixesIn(
    ResolvedUnits units,
    Iterable<String> paths,
  ) async => {
    for (final path in paths)
      if (await units.unitOf(path) case final result?)
        if (_fixed(result) case final content? when content != result.content)
          path: content,
  };

  /// [result]'s text with each import bringing the deprecated element of
  /// an ambiguous name hiding that name; null when no name is ambiguous.
  static String? _fixed(ResolvedUnitResult result) {
    final names = {
      for (final diagnostic in result.diagnostics)
        if (diagnostic.diagnosticCode.lowerCaseName == ambiguousImport)
          result.content.substring(
            diagnostic.offset,
            diagnostic.offset + diagnostic.length,
          ),
    };
    if (names.isEmpty) return null;
    final imports = result.unit.directives
        .whereType<ImportDirective>()
        .toList();
    final edits = <TextEdit>[
      for (final directive in imports)
        if (_deprecatedIn(directive, names, imports) case final hidden
            when hidden.isNotEmpty)
          ?_hiding(directive, hidden),
    ];
    return TextEdit.applyAll(result.content, edits);
  }

  /// The [names] whose element [directive] brings is deprecated while
  /// another of [imports] brings one that is not.
  static List<String> _deprecatedIn(
    ImportDirective directive,
    Set<String> names,
    List<ImportDirective> imports,
  ) => [
    for (final name in names)
      if (_isDeprecated(directive, name) == true &&
          imports.any((other) => _isDeprecated(other, name) == false))
        name,
  ];

  /// Whether the element [directive] brings under [name] is deprecated;
  /// null when it brings none.
  static bool? _isDeprecated(ImportDirective directive, String name) =>
      directive.libraryImport?.namespace.get2(name)?.metadata.hasDeprecated;

  /// The edit making [directive] hide [names]: added to its `hide` when it
  /// has one, a new `hide` otherwise; null when it shows names, as it then
  /// chose the names it brings.
  static TextEdit? _hiding(ImportDirective directive, List<String> names) {
    final listed = names.join(', ');
    final combinators = directive.combinators;
    if (combinators.any((combinator) => combinator is ShowCombinator)) {
      return null;
    }
    if (combinators.whereType<HideCombinator>().lastOrNull case final hide?) {
      return TextEdit.insert(hide.end, ', $listed');
    }
    return TextEdit.insert(directive.semicolon.offset, ' hide $listed');
  }
}
