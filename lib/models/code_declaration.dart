import 'package:fide/models/code_declaration_kind.dart';
import 'package:fide/models/line_column.dart';

/// A declaration of a Dart file, top-level or a member of a type, with
/// the lines it spans, as the AI agent finds and outlines it.
class CodeDeclaration {
  /// Creates the declaration of [name], a [kind] spanning [line] to
  /// [endLine], its node starting at [start], a member of [container]
  /// when it has one.
  const CodeDeclaration({
    required this.name,
    required this.kind,
    required this.line,
    required this.endLine,
    required this.start,
    this.container,
  });

  /// The name it declares; a constructor's is its type's, then its own
  /// after a dot when named.
  final String name;

  /// What it declares.
  final CodeDeclarationKind kind;

  /// The 1-based line of its first token after its documentation and
  /// metadata.
  final int line;

  /// The 1-based line it ends on.
  final int endLine;

  /// Where its node starts, its documentation and metadata included: the
  /// place the resolved analysis finds it at (`CodeNavigator.find`), a
  /// field's or variable's at its own name, as one list declares several.
  final LineColumn start;

  /// The type holding it, a member; null at the top level.
  final String? container;

  /// How many lines it spans, from [line] to [endLine].
  int get lineCount => endLine - line + 1;

  /// Its name, after its type's when a member, as `Foo.bar`.
  String get qualifiedName => switch (container) {
    final type? when kind != CodeDeclarationKind.constructor => '$type.$name',
    _ => name,
  };

  /// Whether it spans the 1-based [line], from [line] to [endLine].
  bool contains(int line) => this.line <= line && line <= endLine;

  /// Whether [written], a name as the model wrote it, names this
  /// declaration: its own name, or its [qualifiedName].
  bool isNamed(String written) => written == name || written == qualifiedName;
}
