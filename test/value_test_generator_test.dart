import 'package:fide/services/value_test_generator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'test_files.dart';

/// The test code writes for the line of [code] holding [at], and those
/// holding one of [others], in a project of one file; null when it writes
/// none.
Future<String?> _generate(
  String code,
  String at, {
  List<String> others = const [],
}) {
  final root = tempDir('fide_value_test').path;
  writeFiles(root, {'pubspec.yaml': 'name: shop\n', 'lib/cart.dart': code});
  final lines = code.split('\n');
  int lineOf(String text) =>
      lines.indexWhere((line) => line.contains(text)) + 1;
  return ValueTestGenerator.generateFor(
    root,
    p.join(root, 'lib', 'cart.dart'),
    gapLines: [lineOf(at)],
    others: [for (final other in others) lineOf(other)],
    testPath: p.join(root, 'test', 'cart_test.dart'),
  );
}

void main() {
  group('copyWith', () {
    const cart = '''
class Cart {
  Cart({required this.count, this.isOpen = false, this.path});
  final int count;
  final bool isOpen;
  final Path? path;
  Cart copyWith({int? count, Path? path, String? note}) {
    return Cart(
      count: count ?? this.count,
      isOpen: isOpen,
      path: path ?? this.path,
    );
  }
}
''';

    test('keeps what it is not given and takes what it is, an object equal '
        'to itself alone by its name', () async {
      final code = await _generate(cart, 'return Cart(');
      expect(
        code,
        allOf(
          contains(
            'final Cart original = Cart(\n'
            'count: 1,\nisOpen: true,\npath: Path(),\n);',
          ),
          startsWith("import 'package:flutter/painting.dart';"),
          contains('expect(copy.isOpen, original.isOpen);'),
          contains('final Path path = Path();'),
          contains('expect(copy.count, 2);'),
          contains('expect(copy.path, path);'),
          isNot(contains('note')),
        ),
      );
    });

    test('is left to the AI when it does more', () async {
      final code = await _generate(
        cart.replaceFirst('count ?? this.count', '(count ?? this.count) + 1'),
        'return Cart(',
      );
      expect(code, isNull);
    });
  });

  group('a constructor', () {
    const failure = '''
class Failure {
  const Failure(this.message, {this.cause});
  final String message;
  final Object? cause;
}
class CartFailure extends Failure {
  const CartFailure(super.message, {super.cause});
}
''';

    test('gives back its values, inherited ones too, built with a loop\'s so '
        'it runs', () async {
      expect(
        await _generate(failure, 'const CartFailure'),
        allOf(
          contains(
            "for (final String message in <String>['message', 'other message']) {",
          ),
          contains(
            "final CartFailure built = CartFailure(\n"
            "message,\ncause: 'cause',\n);",
          ),
          isNot(contains('painting.dart')),
          contains('expect(built.message, message);'),
          contains("expect(built.cause, 'cause');"),
        ),
      );
    });

    test('is tested with its neighbors, each class named', () async {
      final code = await _generate(
        failure,
        'const CartFailure',
        others: ['const Failure('],
      );
      expect(code, contains("test('CartFailure keeps the values"));
      expect(code, contains("test('Failure keeps the values"));
    });

    test('taking a type no value is known of is left to the AI', () async {
      const code =
          'class Cart {\n  Cart(this.socket);\n  final Socket socket;\n}';
      expect(await _generate(code, 'Cart(this'), isNull);
    });
  });

  test('a constant getter of an abstract class is read on a class leaving '
      'it', () async {
    const code = '''
abstract class Item {
  int? get price => null;
}
class Priced extends Item {
  @override
  int? get price => 1;
}
class Gift extends Item {}
''';
    expect(
      await _generate(code, 'price => null'),
      contains('expect(Gift().price, isNull);'),
    );
  });

  group('assignments', () {
    const cart = '''
enum Step { pay, ship }
class Cart {
  Step step = Step.pay;
  int? index;
  bool _open = false;
  bool get isOpen => _open;
  set isOpen(bool value) => _open = value;
  void ship(int at) {
    step = Step.ship;
    index = at;
  }
  void add(int at) {
    index = at + 1;
  }
}
''';

    test('of a method are read back', () async {
      expect(
        await _generate(cart, 'step = Step.ship'),
        allOf(
          contains('expect(changed.step, isNot(Step.ship));'),
          contains('changed.ship(1);'),
          contains('changed.ship(2);'),
          contains('expect(changed.step, Step.ship);'),
          contains('expect(changed.index, 2);'),
        ),
      );
    });

    test('of a computed value are left to the AI', () async {
      expect(await _generate(cart, 'at + 1'), isNull);
    });

    test('of a private field are read through its getter', () async {
      expect(
        await _generate(cart, 'set isOpen'),
        allOf(
          contains('changed.isOpen = true;\nexpect(changed.isOpen, true);'),
          contains('changed.isOpen = false;\nexpect(changed.isOpen, false);'),
        ),
      );
    });
  });

  test('a computed getter, a private class and a generic one are left to '
      'the AI', () async {
    const code = '''
class Cart {
  int get total => 1 + 1;
}
class _Hidden {
  int get one => 1;
}
class Box<T> {
  int get two => 2;
}
''';
    for (final at in ['total', 'one', 'two']) {
      expect(await _generate(code, at), isNull, reason: at);
    }
  });
}
