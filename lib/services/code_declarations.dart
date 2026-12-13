import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:fide/models/code_declaration.dart';
import 'package:fide/models/code_declaration_kind.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/line_column.dart';

/// Reads the declarations of Dart code from its AST: the top-level ones
/// and the members of each type, in the order the code has them.
abstract final class CodeDeclarations {
  /// The declarations of [content], parsed as Dart, its errors aside.
  static List<CodeDeclaration> of(String content) {
    final parsed = parseDart(content);
    final lines = parsed.lineInfo;
    return [
      for (final declaration in parsed.unit.declarations)
        ..._topLevel(declaration, lines),
    ];
  }

  /// The innermost of [declarations] spanning the 1-based [line]: a
  /// method rather than its class; null when none does.
  static CodeDeclaration? innermostAt(
    Iterable<CodeDeclaration> declarations,
    int line,
  ) {
    CodeDeclaration? innermost;
    for (final declaration in declarations) {
      if (declaration.contains(line) &&
          (innermost == null || declaration.lineCount < innermost.lineCount)) {
        innermost = declaration;
      }
    }
    return innermost;
  }

  /// The declarations [declaration] makes: itself, each of its variables
  /// for a variable list, then its members.
  static Iterable<CodeDeclaration> _topLevel(
    CompilationUnitMember declaration,
    LineInfo lines,
  ) sync* {
    final kind = _kindOf(declaration);
    if (declaration case TopLevelVariableDeclaration(:final variables)) {
      for (final variable in variables.variables) {
        yield _declared(
          declaration,
          variable.name.lexeme,
          kind,
          lines,
          at: variable,
        );
      }
    } else {
      for (final name in namesOf(declaration)) {
        yield _declared(declaration, name, kind, lines);
      }
    }
    final type = typeNameOf(declaration) ?? nameOf(declaration);
    if (type == null) return;
    if (declaration case EnumDeclaration(:final body)) {
      for (final constant in body.constants) {
        yield _declared(
          constant,
          constant.name.lexeme,
          CodeDeclarationKind.enumValue,
          lines,
          container: type,
        );
      }
    }
    for (final member in membersOf(declaration)) {
      yield* _members(member, type, lines);
    }
  }

  /// The declarations [member] of [type] makes: each of its variables for
  /// a field.
  static Iterable<CodeDeclaration> _members(
    ClassMember member,
    String type,
    LineInfo lines,
  ) => switch (member) {
    MethodDeclaration(:final name, :final isGetter, :final isSetter) => [
      _declared(
        member,
        name.lexeme,
        isGetter
            ? CodeDeclarationKind.getter
            : isSetter
            ? CodeDeclarationKind.setter
            : CodeDeclarationKind.method,
        lines,
        container: type,
      ),
    ],
    FieldDeclaration(:final fields) => [
      for (final variable in fields.variables)
        _declared(
          member,
          variable.name.lexeme,
          CodeDeclarationKind.field,
          lines,
          container: type,
          at: variable,
        ),
    ],
    ConstructorDeclaration(:final name) => [
      _declared(
        member,
        name == null ? type : '$type.${name.lexeme}',
        CodeDeclarationKind.constructor,
        lines,
        container: type,
      ),
    ],
    _ => const [],
  };

  /// What [declaration] declares.
  static CodeDeclarationKind _kindOf(CompilationUnitMember declaration) =>
      switch (declaration) {
        ClassDeclaration() => CodeDeclarationKind.type,
        MixinDeclaration() => CodeDeclarationKind.mixin,
        EnumDeclaration() => CodeDeclarationKind.enumeration,
        ExtensionTypeDeclaration() => CodeDeclarationKind.extensionType,
        ExtensionDeclaration() => CodeDeclarationKind.extension,
        TypeAlias() => CodeDeclarationKind.typedef,
        FunctionDeclaration(isGetter: true) => CodeDeclarationKind.getter,
        FunctionDeclaration(isSetter: true) => CodeDeclarationKind.setter,
        FunctionDeclaration() => CodeDeclarationKind.function,
        _ => CodeDeclarationKind.variable,
      };

  /// The declaration of [name] that [node] makes, found by the resolved
  /// analysis [at] that node, or at the variable it declares among
  /// others.
  static CodeDeclaration _declared(
    AnnotatedNode node,
    String name,
    CodeDeclarationKind kind,
    LineInfo lines, {
    String? container,
    AstNode? at,
  }) {
    final start = lines.getLocation((at ?? node).offset);
    return CodeDeclaration(
      name: name,
      kind: kind,
      line: lines.lineAt(node.firstTokenAfterCommentAndMetadata.offset),
      endLine: lines.lineAt(node.end),
      start: LineColumn(start.lineNumber, start.columnNumber),
      container: container,
    );
  }
}
