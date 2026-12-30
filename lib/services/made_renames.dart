import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/made_rename.dart';

/// A declaration of a file as a rename leaves it: what declares it, what
/// it is, its type and parameters included, and its name.
typedef _Declared = ({
  String? container,
  String shape,
  String name,
  bool isParameter,
});

/// Tells what two versions of a Dart file declare under another name: of a
/// type, the members (or of a function, the named parameters) with one
/// gone and one new alike but for the name. Two gone alike tell nothing,
/// as either may be the one renamed.
abstract final class MadeRenames {
  /// Stands for a declaration's own name in its shape.
  static const String _ownName = '_';

  /// The renames that turned [before] into [after], types first.
  static List<MadeRename> between(String before, String after) {
    final was = _declaredIn(before);
    final now = _declaredIn(after);
    final types = _renamesOf(
      was.where((declared) => declared.container == null),
      now.where((declared) => declared.container == null),
    );
    // What a renamed type or function holds, compared under its new name
    final names = {for (final rename in types) rename.from: rename.to};
    String? renamed(String? container) {
      if (container == null) return null;
      final [first, ...rest] = container.split('.');
      return [names[first] ?? first, ...rest].join('.');
    }

    return [
      ...types,
      ..._renamesOf([
        for (final declared in was)
          if (declared.container != null)
            (
              container: renamed(declared.container),
              shape: declared.shape,
              name: declared.name,
              isParameter: declared.isParameter,
            ),
      ], now.where((declared) => declared.container != null)),
    ];
  }

  /// Each of [was] gone from [now] whose place exactly one of [now], new,
  /// can take.
  static List<MadeRename> _renamesOf(
    Iterable<_Declared> was,
    Iterable<_Declared> now,
  ) {
    // A field and the parameter filling it have one name, renamed apart
    ({String? container, String name, bool isParameter}) placeOf(
      _Declared declared,
    ) => (
      container: declared.container,
      name: declared.name,
      isParameter: declared.isParameter,
    );
    ({String? container, String shape}) kindOf(_Declared declared) =>
        (container: declared.container, shape: declared.shape);
    final kept = {...was.map(placeOf)}.intersection({...now.map(placeOf)});
    final gone = [
      for (final declared in was)
        if (!kept.contains(placeOf(declared))) declared,
    ];
    final added = [
      for (final declared in now)
        if (!kept.contains(placeOf(declared))) declared,
    ];
    return [
      for (final declared in gone)
        if (gone.where((other) => kindOf(other) == kindOf(declared)).length ==
            1)
          if ([
                for (final other in added)
                  if (kindOf(other) == kindOf(declared)) other,
              ]
              case [final other])
            MadeRename(
              declared.name,
              other.name,
              container: declared.container,
              isParameter: declared.isParameter,
            ),
    ];
  }

  /// What [content] declares: the top level, the members of its types and
  /// the named parameters of all.
  static List<_Declared> _declaredIn(String content) => [
    for (final declaration in parseDart(content).unit.declarations) ...[
      for (final name in namesOf(declaration))
        _declared(name, null, _shapeOf(declaration, name)),
      if (declaration case FunctionDeclaration(
        :final name,
        :final functionExpression,
      ))
        ..._parametersOf(functionExpression.parameters, name.lexeme),
      if (nameOf(declaration) case final type?) ...[
        if (declaration case EnumDeclaration(:final body))
          for (final constant in body.constants)
            _declared(constant.name.lexeme, type, 'constant'),
        for (final member in membersOf(declaration))
          ..._membersOf(member, type),
      ],
    ],
  ];

  /// The declaration of [name] in [container], of the kind [shape] tells.
  static _Declared _declared(
    String name,
    String? container,
    String shape, {
    bool isParameter = false,
  }) => (
    container: container,
    shape: shape,
    name: name,
    isParameter: isParameter,
  );

  /// What [member] of [type] declares.
  static List<_Declared> _membersOf(ClassMember member, String type) =>
      switch (member) {
        FieldDeclaration(:final fields, :final isStatic) => [
          for (final variable in fields.variables)
            _declared(
              variable.name.lexeme,
              type,
              _valueShape(fields.type, isStatic: isStatic),
            ),
        ],
        MethodDeclaration(isGetter: true) => [
          _declared(
            member.name.lexeme,
            type,
            _valueShape(member.returnType, isStatic: member.isStatic),
          ),
        ],
        MethodDeclaration(:final name, :final parameters) => [
          _declared(
            name.lexeme,
            type,
            _callShape(
              member.returnType,
              parameters,
              name.lexeme,
              isStatic: member.isStatic,
            ),
          ),
          ..._parametersOf(parameters, '$type.${name.lexeme}'),
        ],
        ConstructorDeclaration(:final name, :final parameters) => [
          if (name != null)
            _declared(
              name.lexeme,
              type,
              'constructor ${_source(parameters, name.lexeme)}',
            ),
          ..._parametersOf(
            parameters,
            name == null ? type : '$type.${name.lexeme}',
          ),
        ],
        _ => const [],
      };

  /// The named parameters of [parameters], those of [container].
  static List<_Declared> _parametersOf(
    FormalParameterList? parameters,
    String container,
  ) => [
    for (final parameter in parameters?.parameters ?? <FormalParameter>[])
      if (parameter.isNamed)
        if (parameter.name?.lexeme case final name?)
          _declared(publicNameOf(name), container, switch (parameter) {
            FieldFormalParameter() => 'this',
            SuperFormalParameter() => 'super',
            _ => 'parameter ${_source(parameter.type)}',
          }, isParameter: true),
  ];

  /// What [declaration], at the top level, declares as [name]: what it
  /// starts with, and what its type or function holds, not its code.
  static String _shapeOf(CompilationUnitMember declaration, String name) =>
      switch (declaration) {
        FunctionDeclaration(:final functionExpression, :final returnType)
            when !declaration.isGetter =>
          _callShape(returnType, functionExpression.parameters, name),
        FunctionDeclaration(:final returnType) => _valueShape(returnType),
        TopLevelVariableDeclaration(:final variables) => _valueShape(
          variables.type,
        ),
        TypeAlias() => _source(declaration, name),
        _ =>
          '${declaration.firstTokenAfterCommentAndMetadata.lexeme} '
              '${_heldBy(declaration, name)}',
      };

  /// The names the type [declaration] holds, its own among them, such as
  /// a constructor's, as [_ownName].
  static String _heldBy(CompilationUnitMember declaration, String name) => [
    if (declaration case EnumDeclaration(:final body))
      for (final constant in body.constants) constant.name.lexeme,
    for (final member in membersOf(declaration))
      ...switch (member) {
        FieldDeclaration(:final fields) => [
          for (final variable in fields.variables) variable.name.lexeme,
        ],
        MethodDeclaration(:final name) => [name.lexeme],
        ConstructorDeclaration(:final name) => ['new ${name?.lexeme ?? ''}'],
        _ => const <String>[],
      },
  ].join(' ');

  /// What reads as a value of [type]: a field, a variable or a getter.
  static String _valueShape(TypeAnnotation? type, {bool isStatic = false}) =>
      '${isStatic ? 'static ' : ''}value ${_source(type)}';

  /// What is called [name] with [parameters] and returns [type].
  static String _callShape(
    TypeAnnotation? type,
    FormalParameterList? parameters,
    String name, {
    bool isStatic = false,
  }) =>
      '${isStatic ? 'static ' : ''}call ${_source(type)} '
      '${_source(parameters, name)}';

  /// The code of [node], its own [name] as [_ownName], whatever its line
  /// breaks; empty for none.
  static String _source(AstNode? node, [String? name]) => [
    if (node != null)
      for (final token in tokensOf(node))
        token.lexeme == name ? _ownName : token.lexeme,
  ].join(' ');
}
