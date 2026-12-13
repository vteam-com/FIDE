import 'package:fide/models/code_declaration.dart';
import 'package:fide/models/code_declaration_kind.dart';
import 'package:fide/services/code_declarations.dart';
import 'package:flutter_test/flutter_test.dart';

/// Each declaration of [content] as `line-end kind qualifiedName`.
List<String> _described(String content) => [
  for (final CodeDeclaration(:line, :endLine, :kind, :qualifiedName)
      in CodeDeclarations.of(content))
    '$line-$endLine ${kind.label} $qualifiedName',
];

void main() {
  test('reads every kind of declaration with its lines', () {
    final content = [
      'typedef Callback = void Function();', // 1
      'final int a = 1, b = 2;', // 2
      'mixin Tracked {}', // 3
      'extension Twice on int {', // 4
      '  int get twice => this * 2;', // 5
      '}', // 6
      'extension type Meters(double value) {}', // 7
      '@immutable', // 8
      'class Box {', // 9
      '  Box.empty() : size = 0;', // 10
      '  final int size;', // 11
      '  set label(String value) {}', // 12
      '}', // 13
      'int get answer => 42;', // 14
    ].join('\n');

    expect(_described(content), [
      '1-1 typedef Callback',
      '2-2 variable a',
      '2-2 variable b',
      '3-3 mixin Tracked',
      '4-6 extension Twice',
      '5-5 getter Twice.twice',
      '7-7 extension type Meters',
      '9-13 class Box',
      '10-10 constructor Box.empty',
      '11-11 field Box.size',
      '12-12 setter Box.label',
      '14-14 getter answer',
    ]);
  });

  test('each declaration starts where the resolved analysis finds it', () {
    final content = [
      '/// A box.', // 1
      'class Box {', // 2
      '  final int width, height;', // 3
      '}', // 4
      'enum Size { small }', // 5
    ].join('\n');

    expect(
      {
        for (final found in CodeDeclarations.of(content))
          found.qualifiedName: '${found.start}',
      },
      {
        // Its doc comment included, as the analyzer's node starts there
        'Box': '1:1',
        // Each field of a list at its own name
        'Box.width': '3:13',
        'Box.height': '3:20',
        'Size': '5:1',
        'Size.small': '5:13',
      },
    );
  });

  test('a member is named by its own name or after its type', () {
    final method = CodeDeclarations.of('class Box { void open() {} }')
        .singleWhere((found) => found.kind == CodeDeclarationKind.method);

    expect(method.isNamed('open'), isTrue);
    expect(method.isNamed('Box.open'), isTrue);
    expect(method.isNamed('Box'), isFalse);
  });

  test('the innermost declaration holding a line is found', () {
    final declarations = CodeDeclarations.of(
      [
        'class Box {', // 1
        '  void open() {', // 2
        '    print(1);', // 3
        '  }', // 4
        '}', // 5
        '', // 6
      ].join('\n'),
    );

    expect(CodeDeclarations.innermostAt(declarations, 3)?.name, 'open');
    expect(CodeDeclarations.innermostAt(declarations, 5)?.name, 'Box');
    expect(CodeDeclarations.innermostAt(declarations, 6), isNull);
  });

  test('a kind is asked for by its label, its group or any', () {
    expect(CodeDeclarationKind.method.matches('function'), isTrue);
    expect(CodeDeclarationKind.method.matches('Method'), isTrue);
    expect(CodeDeclarationKind.mixin.matches('type'), isTrue);
    expect(CodeDeclarationKind.constructor.matches('any'), isTrue);
    expect(CodeDeclarationKind.field.matches('function'), isFalse);
  });

  test('declarations of a kind are counted in its plural', () {
    expect(CodeDeclarationKind.type.counted(3), '3 classes');
    expect(CodeDeclarationKind.method.counted(1), '1 method');
    expect(CodeDeclarationKind.enumValue.counted(2), '2 enum values');
  });
}
