import 'dart:math';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/services/spelling_suggester.dart';
import 'package:flutter_test/flutter_test.dart';

/// Edits between [a] and [b], a swap of neighbours counting as one, worked
/// out the plain way, as the suggester's must agree with it.
int _plainDistance(String a, String b) {
  final table = [
    for (var i = 0; i <= a.length; i++)
      [for (var j = 0; j <= b.length; j++) i == 0 ? j : (j == 0 ? i : 0)],
  ];
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var value = [
        table[i - 1][j] + 1,
        table[i][j - 1] + 1,
        table[i - 1][j - 1] + cost,
      ].reduce(min);
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
        value = min(value, table[i - 2][j - 2] + 1);
      }
      table[i][j] = value;
    }
  }
  return table[a.length][b.length];
}

/// The first of [known] closest to [word], starting with its letter,
/// within the suggestion distance, found by trying them all.
String? _plainNearest(List<String> known, String word) {
  String? best;
  var bestDistance = AppMetric.spellingMaxSuggestionDistance + 1;
  for (final candidate in known) {
    if (candidate[0] != word[0]) continue;
    final distance = _plainDistance(word, candidate);
    if (distance < bestDistance) {
      best = candidate;
      bestDistance = distance;
    }
  }
  return best;
}

void main() {
  test('suggests within the edits allowed, a swap counting as one', () {
    final suggester = SpellingSuggester(['landscape', 'adaptive', 'test']);

    expect(suggester.nearest('landsacpe'), 'landscape');
    expect(suggester.nearest('adaptve'), 'adaptive');
    expect(suggester.nearest('tesxyz'), isNull);
    // A typo keeps its first letter
    expect(suggester.nearest('best'), isNull);
    expect(suggester.nearest(''), isNull);
  });

  test('of the closest, the first known wins, whatever its length', () {
    expect(SpellingSuggester(['abce', 'abc']).nearest('abcd'), 'abce');
    expect(SpellingSuggester(['abc', 'abce']).nearest('abcd'), 'abc');
  });

  test('agrees with trying every known word', () {
    final random = Random(1);
    const letters = 'abcde';
    String word() => String.fromCharCodes([
      for (var i = 0, n = 3 + random.nextInt(5); i < n; i++)
        letters.codeUnitAt(random.nextInt(letters.length)),
    ]);
    final known = {for (var i = 0; i < 400; i++) word()}.toList();
    final suggester = SpellingSuggester(known);
    for (var i = 0; i < 400; i++) {
      final typo = word();
      if (known.contains(typo)) continue;
      expect(suggester.nearest(typo), _plainNearest(known, typo), reason: typo);
    }
  });
}
