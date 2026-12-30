import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:fide/constants/code_taxonomy.dart';

/// [content] parsed as Dart in the latest language version, keeping what
/// parses when the code has errors, as code being edited often does.
ParseStringResult parseDart(String content) =>
    parseString(content: content, throwIfDiagnostics: false);

/// The members of [declaration], a class, mixin, enum or extension; none
/// for any other declaration.
List<ClassMember> membersOf(CompilationUnitMember declaration) =>
    switch (declaration) {
      ClassDeclaration(:final body) => body.members,
      MixinDeclaration(:final body) => body.members,
      EnumDeclaration(:final body) => body.members,
      ExtensionDeclaration(:final body) => body.members,
      _ => const [],
    };

/// Whether [unit] is a part file: it starts with `part of`.
bool isPartFile(CompilationUnit unit) =>
    unit.directives.any((directive) => directive is PartOfDirective);

/// Whether the library [unit] belongs to spans several files: it has parts
/// or is one, so another file may hold or use its private names.
bool isInSplitLibrary(CompilationUnit unit) =>
    isPartFile(unit) ||
    unit.directives.any((directive) => directive is PartDirective);

/// The URI [unit]'s `part of` directive names its library by; null when
/// it is no part, or names its library by its name.
String? partOfUriIn(CompilationUnit unit) =>
    unit.directives.whereType<PartOfDirective>().firstOrNull?.uri?.stringValue;

/// The URI literals of [directive], an import or export: its own, then
/// each of its conditional ones (`if (dart.library.io) 'io.dart'`).
List<StringLiteral> uriLiteralsOf(NamespaceDirective directive) => [
  directive.uri,
  for (final configuration in directive.configurations) configuration.uri,
];

/// The names [declaration] declares at the top level: a class's, enum's,
/// extension type's, mixin's, named extension's, function's or type
/// alias's, or each of its variables'; none for an unnamed extension.
List<String> namesOf(CompilationUnitMember declaration) =>
    switch (declaration) {
      ClassDeclaration(:final namePart) ||
      EnumDeclaration(:final namePart) ||
      ExtensionTypeDeclaration(:final namePart) => [namePart.typeName.lexeme],
      MixinDeclaration(:final name) ||
      FunctionDeclaration(:final name) ||
      TypeAlias(:final name) => [name.lexeme],
      ExtensionDeclaration(:final name?) => [name.lexeme],
      TopLevelVariableDeclaration(:final variables) => [
        for (final variable in variables.variables) variable.name.lexeme,
      ],
      _ => const [],
    };

/// The name [declaration] declares, the first of its [namesOf]; null
/// when it declares none.
String? nameOf(CompilationUnitMember declaration) =>
    namesOf(declaration).firstOrNull;

/// The name of the type [declaration] declares: a class, enum, extension
/// type or mixin; null for any other declaration.
String? typeNameOf(CompilationUnitMember declaration) => switch (declaration) {
  ClassDeclaration() ||
  EnumDeclaration() ||
  ExtensionTypeDeclaration() ||
  MixinDeclaration() => nameOf(declaration),
  _ => null,
};

/// The name [member] declares, the first variable's for a field; null for
/// an unnamed constructor.
String? memberNameOf(ClassMember member) => switch (member) {
  MethodDeclaration(:final name) => name.lexeme,
  ConstructorDeclaration(:final name) => name?.lexeme,
  FieldDeclaration(:final fields) => fields.variables.first.name.lexeme,
  _ => null,
};

/// The arguments of [arguments] named one of [names], in their order.
Iterable<NamedArgument> namedArguments(
  ArgumentList arguments,
  Set<String> names,
) => arguments.arguments.whereType<NamedArgument>().where(
  (argument) => names.contains(argument.name.lexeme),
);

/// The argument of [arguments] named [name]; null when it isn't given.
NamedArgument? namedArgument(ArgumentList arguments, String name) =>
    namedArguments(arguments, {name}).firstOrNull;

/// The tokens of [node], from its first after its documentation and
/// metadata to its last, found by where it ends: the `>>` closing two type
/// arguments is split in two when parsed, and a node's last token may then
/// be out of the chain of those that follow.
Iterable<Token> tokensOf(AstNode node) sync* {
  Token? token = node is AnnotatedNode
      ? node.firstTokenAfterCommentAndMetadata
      : node.beginToken;
  while (token != null && !token.isEof && token.offset < node.end) {
    yield token;
    token = token.next;
  }
}

/// The identifier tokens of [node], as [tokensOf] lists them: the names it
/// declares and those it refers to.
Iterable<Token> identifierTokens(AstNode node) =>
    tokensOf(node).where((token) => token.type == TokenType.IDENTIFIER);

/// The 1-based line numbers of a parsed file's offsets.
extension LineNumbers on LineInfo {
  /// The 1-based number of the line [offset] is on.
  int lineAt(int offset) => getLocation(offset).lineNumber;

  /// Whether the 1-based [line] is one of those [node] spans.
  bool holds(AstNode node, int line) =>
      lineAt(node.offset) <= line && line <= lineAt(node.end);
}

/// Whether [node] names a member of something written before it: `b` in
/// `a.b`, `a.b()`, `..b` or `Foo.b()`, rather than standing on its own;
/// not after `this.`, which names the class's own member as `b` alone
/// does.
bool isMemberName(SimpleIdentifier node) => switch (node.parent) {
  PrefixedIdentifier(:final identifier) => identifier == node,
  PropertyAccess(:final propertyName, :final realTarget) =>
    propertyName == node && realTarget is! ThisExpression,
  MethodInvocation(:final methodName, :final realTarget, :final isCascaded) =>
    methodName == node &&
        (isCascaded || (realTarget != null && realTarget is! ThisExpression)),
  ConstructorName() => true,
  _ => false,
};

/// The assignment, `++` or `--` writing [name], alone or as the property
/// written, as in `this.count = 1` or `a.b++`; null when [name] is only
/// read, `name!` included.
Expression? writerOf(AstNode name) {
  final target = switch (name.parent) {
    final PrefixedIdentifier prefixed when prefixed.identifier == name =>
      prefixed,
    final PropertyAccess access when access.propertyName == name => access,
    _ => name,
  };
  return switch (target.parent) {
    final AssignmentExpression assignment
        when assignment.leftHandSide == target =>
      assignment,
    final PrefixExpression prefix
        when prefix.operator.type.isIncrementOperator =>
      prefix,
    final PostfixExpression postfix
        when postfix.operator.type.isIncrementOperator =>
      postfix,
    _ => null,
  };
}

/// The first node [test] accepts among [node] and those under it, each
/// before the ones it holds; null when it accepts none.
AstNode? firstNodeWhere(AstNode node, bool Function(AstNode node) test) {
  if (test(node)) return node;
  for (final child in node.childEntities.whereType<AstNode>()) {
    if (firstNodeWhere(child, test) case final found?) return found;
  }
  return null;
}

/// What [body] returns: its expression for `=>`, else the expression of
/// each of its own `return` statements, in source order, leaving out the
/// returns of the closures and local functions inside it, which return
/// for themselves.
List<Expression> returnedBy(FunctionBody body) {
  if (body is ExpressionFunctionBody) return [body.expression];
  final collector = _ReturnCollector();
  body.visitChildren(collector);
  return collector.returned;
}

/// Whether [node], a member, overrides another, as its `@override` says.
bool isOverriding(AnnotatedNode node) => node.metadata.any(
  (annotation) => annotation.name.name == CodeTaxonomy.overrideAnnotation,
);

/// Whether [node] calls the function [name], on no target, anywhere
/// within it: a test file calling `testWidgets`.
bool callsFunction(AstNode node, String name) {
  final finder = _CallFinder(name);
  node.accept(finder);
  return finder.found;
}

/// Finds a call of a function by its name, for [callsFunction].
class _CallFinder extends RecursiveAstVisitor<void> {
  /// Creates the finder of a call of [_name].
  _CallFinder(this._name);

  /// The function looked for.
  final String _name;

  /// Whether a call of [_name] was found.
  bool found = false;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target == null && node.methodName.name == _name) {
      found = true;
      return;
    }
    super.visitMethodInvocation(node);
  }
}

/// Collects the expressions a function body's own `return` statements
/// return, for [returnedBy].
class _ReturnCollector extends RecursiveAstVisitor<void> {
  /// The returned expressions, in source order.
  final List<Expression> returned = [];

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Its returns are the closure's, not the body's
  }

  @override
  void visitReturnStatement(ReturnStatement node) {
    if (node.expression case final expression?) returned.add(expression);
  }
}

/// The underscores starting a private Dart name.
final RegExp _privacyPrefix = RegExp('^_+');

/// [name] without the underscores making it private: `_name` as `name`,
/// such as the name a call passes the private named parameter `this._name`
/// by.
String publicNameOf(String name) => name.replaceFirst(_privacyPrefix, '');
