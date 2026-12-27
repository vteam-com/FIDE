import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:fide/constants/code_taxonomy.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_hints.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/widget_kinds.dart';
import 'package:path/path.dart' as p;

/// Groups the lines of a file the tests never ran into the declarations
/// holding them, a [CoverageGap] each, sorted by what closes them with
/// what [CoverageHints] tell of the project.
class CoverageGapFinder {
  /// Creates the finder sorting gaps with [_hints], telling widgets and
  /// their states with [kinds], those of the project's classes; with
  /// those of each file's own classes when not given.
  const CoverageGapFinder(this._hints, {this._kinds});

  final CoverageHints _hints;

  final WidgetKinds? _kinds;

  /// The gaps of [unit], the parsed file at [path], whose [uncovered]
  /// lines, in order, the tests never ran; in the order of the file.
  List<CoverageGap> gapsOf(
    String path,
    CompilationUnit unit,
    List<int> uncovered,
  ) {
    if (uncovered.isEmpty) return const [];
    final kinds = _kinds ?? WidgetKinds.ofUnits([unit]);
    final declarations = [
      for (final declaration in unit.declarations)
        ..._declared(declaration, unit.lineInfo, kinds),
    ];
    final byDeclaration = <_Declaration?, List<int>>{};
    for (final line in uncovered) {
      final holder = declarations
          .where((d) => d.start <= line && line <= d.last)
          .firstOrNull;
      (byDeclaration[holder] ??= []).add(line);
    }
    return [
      for (final MapEntry(key: declaration, value: lines)
          in byDeclaration.entries)
        CoverageGap(
          location: SourceLocation(path, declaration?.first ?? lines.first),
          name: declaration?.name ?? p.basename(path),
          lines: lines,
          kind: _kindOf(path, declaration),
        ),
    ];
  }

  /// What closes the gap of [declaration] in the file at [path].
  CoverageGapKind _kindOf(String path, _Declaration? declaration) {
    final dead = _hints.deadLines[path] ?? const {};
    if (_hints.deadFiles.contains(path) ||
        (declaration != null &&
            dead.any(
              (line) =>
                  (declaration.first <= line && line <= declaration.last) ||
                  declaration.ownerLines.contains(line),
            ))) {
      return CoverageGapKind.unused;
    }
    if (declaration?.name == CodeTaxonomy.mainFunction) {
      return CoverageGapKind.entryPoint;
    }
    if ((declaration?.isWidget ?? false) &&
        !_hints.testedFiles.contains(path)) {
      return CoverageGapKind.untestedWidget;
    }
    return CoverageGapKind.untested;
  }

  /// The declarations [node] makes: a function or variable, or the
  /// members of a class, mixin, enum or extension, named after it, a
  /// widget's or a `State`'s as [kinds] tells.
  static List<_Declaration> _declared(
    CompilationUnitMember node,
    LineInfo lines,
    WidgetKinds kinds,
  ) {
    _Declaration declaration(
      AnnotatedNode node,
      String name, {
      Set<int> ownerLines = const {},
      bool isWidget = false,
    }) => (
      name: name,
      // A report tells a function's own line at its first annotation
      start: lines.lineAt(
        (node.metadata.firstOrNull ?? node.firstTokenAfterCommentAndMetadata)
            .offset,
      ),
      first: lines.lineAt(node.firstTokenAfterCommentAndMetadata.offset),
      last: lines.lineAt(node.end),
      ownerLines: ownerLines,
      isWidget: isWidget,
    );
    final owner = switch (node) {
      ClassDeclaration() => _ownerName(node, kinds),
      MixinDeclaration() ||
      EnumDeclaration() ||
      ExtensionDeclaration() => nameOf(node) ?? 'extension',
      _ => null,
    };
    final members = membersOf(node);
    final isWidget =
        node is ClassDeclaration && kinds.declaresWidgetOrState(node);
    if (owner != null) {
      final first = lines.lineAt(node.firstTokenAfterCommentAndMetadata.offset);
      final last = members.isEmpty
          ? lines.lineAt(node.end)
          : lines.lineAt(members.first.offset) - 1;
      final header = {for (var line = first; line <= last; line++) line};
      return [
        declaration(node, owner, isWidget: isWidget),
        for (final member in members)
          declaration(
            member,
            '$owner.${_memberName(member, owner)}',
            ownerLines: header,
            isWidget: isWidget,
          ),
      ].reversed.toList();
    }
    return switch (node) {
      FunctionDeclaration(:final name) => [declaration(node, name.lexeme)],
      TopLevelVariableDeclaration(:final variables) => [
        declaration(node, variables.variables.first.name.lexeme),
      ],
      _ => const [],
    };
  }

  /// The name a member of [owner] is listed under: a constructor as
  /// `new` or its name, a field by its first variable.
  static String _memberName(ClassMember member, String owner) =>
      switch (member) {
        MethodDeclaration(:final name) => name.lexeme,
        ConstructorDeclaration(:final name) => name?.lexeme ?? 'new',
        FieldDeclaration(:final fields) => fields.variables.first.name.lexeme,
        _ => owner,
      };

  /// The name the members of [node] are listed under: a `State`'s
  /// widget's, as it is part of its widget, else its own.
  static String _ownerName(ClassDeclaration node, WidgetKinds kinds) {
    final name = node.namePart.typeName.lexeme;
    return kinds.widgetOf(name) ?? name;
  }
}

/// A declaration holding lines: its name, the 1-based line its annotations
/// start on, its first line after them and its last, the header lines of the class holding it, and whether a test
/// pumping a widget runs it.
typedef _Declaration = ({
  String name,
  int start,
  int first,
  int last,
  Set<int> ownerLines,
  bool isWidget,
});
