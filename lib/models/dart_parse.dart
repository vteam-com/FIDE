import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/line_info.dart';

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

/// The URI [unit]'s `part of` directive names its library by; null when
/// it is no part, or names its library by its name.
String? partOfUriIn(CompilationUnit unit) =>
    unit.directives.whereType<PartOfDirective>().firstOrNull?.uri?.stringValue;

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

/// The identifier tokens of [node], from its first token after its
/// documentation and metadata to its last: the names it declares and
/// those it refers to.
Iterable<Token> identifierTokens(AstNode node) sync* {
  final first = node is AnnotatedNode
      ? node.firstTokenAfterCommentAndMetadata
      : node.beginToken;
  for (Token token = first; ; token = token.next!) {
    if (token.type == TokenType.IDENTIFIER) yield token;
    if (token == node.endToken || token.isEof) return;
  }
}

/// The 1-based line numbers of a parsed file's offsets.
extension LineNumbers on LineInfo {
  /// The 1-based number of the line [offset] is on.
  int lineAt(int offset) => getLocation(offset).lineNumber;
}
