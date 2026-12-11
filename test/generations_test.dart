import 'package:fide/services/generations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a start holds until the next start or supersede', () {
    final generations = Generations();
    final first = generations.start();
    expect(generations.holds(first), isTrue);

    final second = generations.start();
    expect(generations.holds(first), isFalse);
    expect(generations.holds(second), isTrue);

    generations.supersede();
    expect(generations.holds(second), isFalse);
  });

  test('current joins the generation without superseding it', () {
    final generations = Generations();
    final started = generations.start();
    final joined = generations.current;
    expect(generations.holds(started), isTrue);
    expect(generations.holds(joined), isTrue);

    generations.supersede();
    expect(generations.holds(joined), isFalse);
  });
}
