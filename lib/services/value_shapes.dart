import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/services/class_members.dart';

/// A class and its member holding a gap's lines.
typedef ValueMember = ({ClassDeclaration type, ClassMember member});

/// Tells, from its syntax alone, the code that only hands values on.
class ValueShapes {
  const ValueShapes._();

  /// The name of the method copying an object with some values replaced.
  static const String copyWith = 'copyWith';

  /// The public class of [unit] without type parameters and its member
  /// holding every one of [lines]; null when there is none.
  static ValueMember? memberAt(CompilationUnit unit, List<int> lines) {
    for (final declaration in unit.declarations.whereType<ClassDeclaration>()) {
      if (declaration.namePart.typeParameters != null ||
          Identifier.isPrivateName(nameOf(declaration)!)) {
        continue;
      }
      for (final member in membersOf(declaration)) {
        final first = unit.lineInfo.lineAt(member.offset);
        final last = unit.lineInfo.lineAt(member.end);
        if (lines.every((line) => first <= line && line <= last)) {
          return (type: declaration, member: member);
        }
      }
    }
    return null;
  }

  /// Whether [member] may only hand values on, told before the project is
  /// read.
  static bool isValueShaped(ClassMember member) => switch (member) {
    ConstructorDeclaration(:final name, :final factoryKeyword) =>
      factoryKeyword == null && !Identifier.isPrivateName(name?.lexeme ?? ''),
    MethodDeclaration(:final name) when Identifier.isPrivateName(name.lexeme) =>
      false,
    MethodDeclaration(isGetter: true) => constantOf(member) != null,
    MethodDeclaration(isStatic: false, :final name) =>
      name.lexeme == copyWith || assignmentsOf(member) != null,
    _ => false,
  };

  /// The literal [getter] returns and does nothing else; null for any other
  /// getter.
  static Expression? constantOf(MethodDeclaration getter) =>
      switch (getter.body) {
        ExpressionFunctionBody(
          expression: final expression &&
              (NullLiteral() ||
                  BooleanLiteral() ||
                  IntegerLiteral() ||
                  DoubleLiteral() ||
                  SimpleStringLiteral()),
        ) =>
          expression,
        _ => null,
      };

  /// The fields [method] assigns, each with its value, when that is all it
  /// does; null otherwise.
  static List<({String field, Expression value})>? assignmentsOf(
    MethodDeclaration method,
  ) {
    final body = method.body;
    final assigned = switch (body) {
      ExpressionFunctionBody(:final expression) => [expression],
      BlockFunctionBody(:final block) => [
        for (final statement in block.statements)
          statement is ExpressionStatement ? statement.expression : null,
      ],
      _ => const <Expression?>[],
    };
    final found = <({String field, Expression value})>[];
    for (final expression in assigned) {
      if (expression is! AssignmentExpression ||
          expression.operator.type != TokenType.EQ) {
        return null;
      }
      final field = ClassMembers.ownNameOf(expression.leftHandSide);
      if (field == null) return null;
      found.add((field: field, value: expression.rightHandSide));
    }
    return found.isEmpty ? null : found;
  }
}
