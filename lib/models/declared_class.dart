import 'package:analyzer/dart/ast/ast.dart';

/// A class as its declaration writes it, all that [WidgetKinds] reads of
/// parsed code: its name, the class it extends and that class's first
/// type argument, without import prefixes.
///
/// Light enough to keep for a file while it doesn't change, as the
/// project's categories do, where the parsed code isn't.
class DeclaredClass {
  /// Creates the class [name], extending [superclass] given
  /// [typeArgument].
  const DeclaredClass(this.name, {this.superclass, this.typeArgument});

  /// The class [declaration] declares.
  factory DeclaredClass.of(ClassDeclaration declaration) {
    final superclass = declaration.extendsClause?.superclass;
    return DeclaredClass(
      declaration.namePart.typeName.lexeme,
      superclass: superclass?.name.lexeme,
      typeArgument: switch (superclass?.typeArguments?.arguments.firstOrNull) {
        NamedType(:final name) => name.lexeme,
        _ => null,
      },
    );
  }

  /// The classes [unit] declares.
  static List<DeclaredClass> allIn(CompilationUnit unit) => [
    for (final declaration in unit.declarations.whereType<ClassDeclaration>())
      DeclaredClass.of(declaration),
  ];

  /// The class's name.
  final String name;

  /// The name of the class it extends; null when it extends none.
  final String? superclass;

  /// The first type argument of [superclass], such as a `State`'s widget;
  /// null when it has none.
  final String? typeArgument;
}
