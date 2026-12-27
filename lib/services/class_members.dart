import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/services/preview_type_resolver.dart';

/// Reads what the project's classes declare from their syntax alone,
/// following the classes they extend across files.
class ClassMembers {
  /// Creates the reader finding classes with [_resolver].
  const ClassMembers(this._resolver);

  final PreviewTypeResolver _resolver;

  /// The public getter of the class [symbol] returning its private field [field];
  /// null without one.
  String? getterOf(PreviewSymbol symbol, String field) {
    for (final member in _membersOf(symbol).whereType<MethodDeclaration>()) {
      if (member.isGetter &&
          !Identifier.isPrivateName(member.name.lexeme) &&
          returnedBy(member.body).map(ownNameOf).singleOrNull == field) {
        return member.name.lexeme;
      }
    }
    return null;
  }

  /// Whether the class [symbol] itself declares the member [name].
  bool declares(PreviewSymbol symbol, String name) => _membersOf(symbol).any(
    (member) => switch (member) {
      MethodDeclaration(name: final declared) => declared.lexeme == name,
      FieldDeclaration(:final fields) => fields.variables.any(
        (variable) => variable.name.lexeme == name,
      ),
      _ => false,
    },
  );

  /// The public fields and getters an object of the class [symbol] has,
  /// those of the project's classes it extends or mixes in included: by
  /// name, the type each writes and the library it is written in. The
  /// classes [seen] already are left out.
  Map<String, ({String? type, String library})> readableOf(
    PreviewSymbol symbol, [
    Set<String>? seen,
  ]) {
    final read = seen ?? {};
    if (!read.add('${symbol.path}#${symbol.name}')) return const {};
    final found = <String, ({String? type, String library})>{};
    void add(String name, TypeAnnotation? type) {
      if (Identifier.isPrivateName(name)) return;
      found[name] = (type: type?.toSource(), library: symbol.library);
    }

    for (final member in _membersOf(symbol)) {
      switch (member) {
        case FieldDeclaration(isStatic: false, :final fields):
          for (final variable in fields.variables) {
            add(variable.name.lexeme, fields.type);
          }
        case MethodDeclaration(
          isGetter: true,
          isStatic: false,
          :final name,
          :final returnType,
        ):
          add(name.lexeme, returnType);
        default:
      }
    }
    for (final name
        in symbol.scan.classNamed(symbol.name)?.supertypes ??
            const <String>[]) {
      final above = _resolver.resolve(name, library: symbol.library);
      if (above == null) continue;
      for (final MapEntry(:key, :value) in readableOf(above, read).entries) {
        found.putIfAbsent(key, () => value);
      }
    }
    return found;
  }

  /// The members the class [symbol] declares.
  List<ClassMember> _membersOf(PreviewSymbol symbol) {
    final unit = parseDart(_resolver.contentOf(symbol.path)).unit;
    return [
      for (final declaration in unit.declarations)
        if (nameOf(declaration) == symbol.name) ...membersOf(declaration),
    ];
  }

  /// The name of the class's member [expression] is, written alone or after
  /// `this.`; null for anything else.
  static String? ownNameOf(Expression expression) => switch (expression) {
    SimpleIdentifier(:final name) => name,
    PropertyAccess(target: ThisExpression(), :final propertyName) =>
      propertyName.name,
    _ => null,
  };
}
