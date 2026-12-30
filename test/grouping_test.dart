import 'package:fide/models/grouping.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('groups items by key, keys and items in the order first seen', () {
    final byLength = ['bb', 'a', 'cc', 'd'].groupedBy((word) => word.length);

    expect(byLength.keys, [2, 1]);
    expect(byLength, {
      2: ['bb', 'cc'],
      1: ['a', 'd'],
    });
    expect(const <String>[].groupedBy((word) => word), isEmpty);
  });

  test('counts how many times each item is there', () {
    expect(['b', 'a', 'b'].tallied, {'b': 2, 'a': 1});

    final counts = {'a': 1}
      ..tally('a')
      ..tally('b', 3);
    expect(counts, {'a': 2, 'b': 3});
  });
}
