import 'package:fide/services/code_mutations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// The changes to [code] running [lines], as `line: after`.
  List<String> changes(String code, Set<int> lines) => [
    for (final change in CodeMutations.of(code, lines))
      '${change.line}: ${change.after}',
  ];

  test('turns the flags and comparisons of the statements run', () {
    const code = '''
int f(int a) {
  if (a < 2 && a != 0) return 1;
  return g(
    a,
    flag: true,
  );
}
''';

    expect(changes(code, {2}), [
      '2: a >= 2',
      '2: a < 2 || a != 0',
      '2: a == 0',
    ]);
    expect(changes(code, {3}), ['5: flag: false']);
  });

  test('leaves loops alone, as they could never end, and asserts', () {
    const code = '''
void f(int a) {
  assert(a > 0);
  while (a > 0) {
    a--;
  }
  for (var i = 0; i < a; i++) {}
}
''';

    expect(changes(code, {2, 3, 4, 6}), isEmpty);
  });

  test('leaves a library with parts alone', () {
    expect(changes("part 'b.dart';\nbool f() => true;\n", {2}), isEmpty);
  });
}
