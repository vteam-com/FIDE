import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';

/// Finds what a name in resolved code refers to: the one name every
/// lookup (callers, callees, renames, Go to Definition) reads it through.
class NameLocator {
  const NameLocator._();

  /// What [name] refers to: its element, else, for a name an assignment,
  /// `++` or `--` writes, what the writing expression records.
  static Element? referencedBy(SimpleIdentifier name) =>
      name.element ?? _written(name);

  /// What the name at the caret [offset] of [unit] refers to: the name the
  /// character after the caret is in, else the one before it, so a caret
  /// just past a name counts; null when neither is a resolved name.
  ///
  /// A constructor call's class name refers to the constructor called,
  /// a `this.` or `super.` parameter to the field or parameter it fills,
  /// and the name a declaration declares (a class's, a variable's, a
  /// method's) to what it declares.
  static Element? elementAt(CompilationUnit unit, int offset) =>
      _elementOf(nodeAt(unit, offset), offset) ??
      _elementOf(nodeAt(unit, offset - 1), offset - 1);

  /// The innermost node under [node] spanning the character at [offset],
  /// such as the declaration whose name a diagnostic points at.
  static AstNode nodeAt(AstNode node, int offset) {
    for (final child in node.childEntities) {
      if (child is AstNode && child.offset <= offset && offset < child.end) {
        return nodeAt(child, offset);
      }
    }
    return node;
  }

  /// What the name of [node] spanning the character at [offset] refers to,
  /// as declared (not a generic member's instantiation); null when no
  /// resolved name of [node] spans it.
  static Element? _elementOf(AstNode node, int offset) {
    bool spans(int start, int end) => start <= offset && offset < end;
    final element = switch (node) {
      SimpleIdentifier() => referencedBy(node),
      NamedType(:final name, :final parent) when spans(name.offset, name.end) =>
        parent is ConstructorName ? parent.element : node.element,
      ImportPrefixReference() => node.element,
      NamedArgument(:final name) when spans(name.offset, name.end) =>
        node.correspondingParameter,
      FieldFormalParameter(:final name) when spans(name.offset, name.end) =>
        switch (node.declaredFragment?.element) {
          FieldFormalParameterElement(:final field) => field,
          _ => null,
        },
      SuperFormalParameter(:final name) when spans(name.offset, name.end) =>
        switch (node.declaredFragment?.element) {
          SuperFormalParameterElement(:final superConstructorParameter) =>
            superConstructorParameter,
          _ => null,
        },
      _ => _declaredAt(node, offset),
    };
    return element?.baseElement;
  }

  /// What the declaration holding [node] declares when its own name spans
  /// the character at [offset], a token of the declaration rather than a
  /// name node; null otherwise.
  static Element? _declaredAt(AstNode node, int offset) {
    final fragment = node.thisOrAncestorOfType<Declaration>()?.declaredFragment;
    final start = fragment?.nameOffset;
    final name = fragment?.name;
    if (fragment == null || start == null || name == null) return null;
    return start <= offset && offset < start + name.length
        ? fragment.element
        : null;
  }

  /// What [name] refers to when an assignment, `++` or `--` writes it,
  /// which the analyzer records on the writing expression, not the name.
  static Element? _written(SimpleIdentifier name) {
    // The name may be the property written, as in `a.b = 1`
    final target = switch (name.parent) {
      final PrefixedIdentifier prefixed when prefixed.identifier == name =>
        prefixed,
      final PropertyAccess access when access.propertyName == name => access,
      _ => name,
    };
    return switch (target.parent) {
      AssignmentExpression(:final leftHandSide, :final writeElement)
          when leftHandSide == target =>
        writeElement,
      PrefixExpression(:final operand, :final writeElement)
          when operand == target =>
        writeElement,
      PostfixExpression(:final operand, :final writeElement)
          when operand == target =>
        writeElement,
      _ => null,
    };
  }
}
