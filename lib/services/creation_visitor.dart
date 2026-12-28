import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

/// Visits what may create an object, at any depth: `Text()` reads as a
/// constructor in resolved code or after `new` or `const`, and as a method
/// call in code only parsed.
abstract class CreationVisitor extends RecursiveAstVisitor<void> {
  /// Handles [node], a constructor or method call, before the code in it.
  void visitCall(Expression node);

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    visitCall(node);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    visitCall(node);
    super.visitMethodInvocation(node);
  }
}
