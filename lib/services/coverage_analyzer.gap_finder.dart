import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_hints.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:path/path.dart' as p;

/// Groups the lines of a file the tests never ran into the declarations
/// holding them, a [CoverageGap] each, sorted by what closes them with
/// what [CoverageHints] tell of the project.
class CoverageGapFinder {
  /// Creates the finder sorting gaps with [_hints].
  const CoverageGapFinder(this._hints);

  /// The name of the app's entry point.
  static const String _entryPoint = 'main';

  /// What a widget's class name ends with, as the class it extends does,
  /// such as `StatelessWidget`.
  static const String _widgetSuffix = 'Widget';

  /// What the class a widget's state extends ends with, such as `State`
  /// and Riverpod's `ConsumerState`.
  static const String _stateSuffix = 'State';

  final CoverageHints _hints;

  /// The gaps of [content], the file at [path], whose [uncovered] lines,
  /// in order, the tests never ran; in the order of the file.
  List<CoverageGap> gapsOf(String path, String content, List<int> uncovered) {
    if (uncovered.isEmpty) return const [];
    final unit = parseDart(content).unit;
    final declarations = [
      for (final declaration in unit.declarations)
        ..._declared(declaration, unit.lineInfo),
    ];
    final byDeclaration = <_Declaration?, List<int>>{};
    for (final line in uncovered) {
      final holder = declarations
          .where((d) => d.first <= line && line <= d.last)
          .firstOrNull;
      (byDeclaration[holder] ??= []).add(line);
    }
    return [
      for (final MapEntry(key: declaration, value: lines)
          in byDeclaration.entries)
        CoverageGap(
          path: path,
          name: declaration?.name ?? p.basename(path),
          line: declaration?.first ?? lines.first,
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
    if (declaration?.name == _entryPoint) return CoverageGapKind.entryPoint;
    if ((declaration?.isWidget ?? false) &&
        !_hints.testedFiles.contains(path)) {
      return CoverageGapKind.untestedWidget;
    }
    return CoverageGapKind.untested;
  }

  /// The declarations [node] makes: a function or variable, or the
  /// members of a class, mixin, enum or extension, named after it.
  static List<_Declaration> _declared(
    CompilationUnitMember node,
    LineInfo lines,
  ) {
    int lineAt(int offset) => lines.getLocation(offset).lineNumber;
    _Declaration declaration(
      AnnotatedNode node,
      String name, {
      Set<int> ownerLines = const {},
      bool isWidget = false,
    }) => (
      name: name,
      first: lineAt(node.firstTokenAfterCommentAndMetadata.offset),
      last: lineAt(node.end),
      ownerLines: ownerLines,
      isWidget: isWidget,
    );
    final owner = switch (node) {
      ClassDeclaration() => _ownerName(node),
      MixinDeclaration(:final name) => name.lexeme,
      EnumDeclaration(:final namePart) => namePart.typeName.lexeme,
      ExtensionDeclaration(:final name) => name?.lexeme ?? 'extension',
      _ => null,
    };
    final members = membersOf(node);
    final isWidget = node is ClassDeclaration && _isWidgetClass(node);
    if (owner != null) {
      final first = lineAt(node.firstTokenAfterCommentAndMetadata.offset);
      final last = members.isEmpty
          ? lineAt(node.end)
          : lineAt(members.first.offset) - 1;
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
  static String _ownerName(ClassDeclaration node) {
    final superclass = node.extendsClause?.superclass;
    final widget = superclass?.typeArguments?.arguments.firstOrNull;
    if ((superclass?.name.lexeme.endsWith(_stateSuffix) ?? false) &&
        widget is NamedType) {
      return widget.name.lexeme;
    }
    return node.namePart.typeName.lexeme;
  }

  /// Whether [node] is a widget or a widget's `State`, which a test
  /// pumping the widget runs.
  static bool _isWidgetClass(ClassDeclaration node) {
    final superclass = node.extendsClause?.superclass;
    final name = superclass?.name.lexeme ?? '';
    return name.endsWith(_widgetSuffix) ||
        (name.endsWith(_stateSuffix) &&
            (superclass?.typeArguments?.arguments.isNotEmpty ?? false));
  }
}

/// A declaration holding lines: its name, its first and last 1-based
/// lines, the header lines of the class holding it, and whether a test
/// pumping a widget runs it.
typedef _Declaration = ({
  String name,
  int first,
  int last,
  Set<int> ownerLines,
  bool isWidget,
});
