import 'package:fide/models/dart_parse.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('holds tells the lines a node spans, both ends included', () {
    final unit = parseDart('int a = 1;\nvoid b() {\n}\nint c = 2;\n').unit;
    final function = unit.declarations[1];

    expect(
      [
        for (var line = 1; line <= 4; line++)
          unit.lineInfo.holds(function, line),
      ],
      [false, true, true, false],
    );
  });

  test('tokensOf reads a node to its end past a >> split in two', () {
    final unit = parseDart(
      '/// Its documentation.\nMap<int, List<int>> a() => {};\nint b = 1;\n',
    ).unit;

    expect(tokensOf(unit.declarations.first).map((token) => token.lexeme), [
      ...['Map', '<', 'int', ',', 'List', '<', 'int', '>', '>'],
      ...['a', '(', ')', '=>', '{', '}', ';'],
    ]);
    expect(identifierTokens(unit).map((token) => token.lexeme), [
      ...['Map', 'int', 'List', 'int', 'a', 'int', 'b'],
    ]);
  });

  test('isInSplitLibrary knows a library with parts and its parts', () {
    bool isSplit(String code) => isInSplitLibrary(parseDart(code).unit);

    expect(isSplit("part 'a.part.dart';"), isTrue);
    expect(isSplit("part of 'a.dart';"), isTrue);
    expect(isSplit("import 'a.dart';"), isFalse);
  });
}
