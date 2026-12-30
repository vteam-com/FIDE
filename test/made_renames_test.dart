import 'package:fide/models/made_rename.dart';
import 'package:fide/services/made_renames.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tells a type renamed and, under its new name, its members', () {
    expect(
      MadeRenames.between(
        'class Cart { final int count = 0; void add(int n) {} }',
        'class Basket { final int size = 0; void add(int n) {} }',
      ),
      // Its members changed too: nothing tells Cart and Basket are one
      isEmpty,
    );
    expect(
      MadeRenames.between(
        'class Cart { Cart.of(int n); void add(int n) {} }',
        'class Basket { Basket.of(int n); void add(int n) {} }',
      ),
      [const MadeRename('Cart', 'Basket')],
    );
  });

  test('tells a member, an enum value, a function and a parameter renamed', () {
    expect(
      MadeRenames.between(
        'class A { final String name = ""; int get total => 0; }\n'
            'enum Kind { one, two }\n'
            'int sum(List<int> of, {int from = 0}) => 0;\n',
        'class A { final String title = ""; int get total => 0; }\n'
            'enum Kind { one, second }\n'
            'int sum(List<int> of, {int start = 0}) => 0;\n',
      ),
      unorderedEquals([
        const MadeRename('name', 'title', container: 'A'),
        const MadeRename('two', 'second', container: 'Kind'),
        const MadeRename('from', 'start', container: 'sum', isParameter: true),
      ]),
    );
  });

  test('a field and the parameter filling it are renamed apart', () {
    expect(
      MadeRenames.between(
        'class A { const A({required this.name}); final String name; }',
        'class A { const A({required this.name}); final String title; }',
      ),
      [const MadeRename('name', 'title', container: 'A')],
    );
  });

  test('tells nothing of two gone or two added alike, nor of another type', () {
    for (final (before, after) in [
      ('class A { int a = 0; int b = 0; }', 'class A { int c = 0; }'),
      ('class A { int a = 0; }', 'class A { int b = 0; int c = 0; }'),
      ('class A { int a = 0; }', 'class A { String b = ""; }'),
      ('int a = 0;', 'int a = 0; int b = 0;'),
    ]) {
      expect(MadeRenames.between(before, after), isEmpty, reason: after);
    }
  });
}
