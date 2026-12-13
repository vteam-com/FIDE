import 'package:fide/models/code_references.dart';
import 'package:fide/models/source_location.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('finds the code spans outside fenced blocks and links', () {
    const markdown =
        'Use `Cart.add` here.\n'
        '```dart\n'
        'final `not` = 1;\n'
        '```\n'
        'See [`linked`](https://dart.dev) and `lib/a.dart`.';

    expect(
      [for (final span in CodeReferences.spansIn(markdown)) span.text],
      ['Cart.add', 'lib/a.dart'],
    );
    final last = CodeReferences.spansIn(markdown).last;
    expect(markdown.substring(last.start, last.end), '`lib/a.dart`');
  });

  test('links the spans naming a place, which their links open', () {
    const cart = SourceLocation('/project/lib/cart.dart', 3);
    const init = SourceLocation('/project/lib/init.dart', 1);
    const references = CodeReferences({'Cart': cart, '__init__': init});

    final linked = references.linked(
      '`Cart` calls `build` and `__init__`, then `Cart` again.',
    );

    expect(
      linked,
      '[Cart](fide-code:0) calls `build` and [\\_\\_init\\_\\_](fide-code:1), '
      'then [Cart](fide-code:0) again.',
    );
    expect(references.placeOf('fide-code:0'), cart);
    expect(references.placeOf('fide-code:1'), init);
    expect(references.placeOf('fide-code:2'), isNull);
    expect(references.placeOf('https://dart.dev'), isNull);
    expect(CodeReferences.none.linked('`Cart`'), '`Cart`');
  });
}
