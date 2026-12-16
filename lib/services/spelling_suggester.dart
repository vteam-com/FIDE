import 'dart:typed_data';

import 'package:fide/constants/core_constants.dart';

/// Suggests the known word closest to an unknown one, within
/// [AppMetric.spellingMaxSuggestionDistance] edits (insertions, deletions,
/// substitutions or swaps of neighbours), among the known words starting
/// with the same letter, as a typo keeps its first letter.
///
/// The known words are indexed by their first letter and their length, so
/// only the lengths a suggestion can have are scanned; of the closest, the
/// first in the known words' order wins. Suggestions are cached per word,
/// for as long as the suggester lives.
class SpellingSuggester {
  /// Creates the suggester of the closest of [known], lowercase, in their
  /// order.
  SpellingSuggester(Iterable<String> known) : _index = _indexOf(known);

  /// The known words by their first letter's code unit, then by their
  /// length.
  final Map<int, Map<int, _Bucket>> _index;

  /// The suggestion of each word asked, by the word.
  final Map<String, String?> _cache = {};

  /// The rows of the edit-distance table, reused from one word to the next:
  /// the one before a swap of neighbours looks back to, the previous one
  /// and the current one.
  final _EditRows _rows = _EditRows();

  /// The known word closest to [word], within
  /// [AppMetric.spellingMaxSuggestionDistance] edits, starting with the
  /// same letter; the first in the known words' order of the closest; null
  /// when none is near or [word] is empty.
  String? nearest(String word) {
    if (_cache.containsKey(word)) return _cache[word];
    return _cache[word] = word.isEmpty ? null : _closest(word);
  }

  /// See [nearest], computed afresh.
  String? _closest(String word) {
    final byLength = _index[word.codeUnitAt(0)];
    if (byLength == null) return null;
    const maxDistance = AppMetric.spellingMaxSuggestionDistance;
    String? best;
    var bestDistance = maxDistance + 1;
    var bestRank = 0;
    // A word of another length is at least that difference away: a closer
    // word lies within the best distance found so far, or at it when it
    // comes before the best in the known words' order
    for (var gap = 0; gap <= bestDistance && gap <= maxDistance; gap++) {
      for (final length in {word.length - gap, word.length + gap}) {
        final bucket = byLength[length];
        if (bucket == null) continue;
        for (var i = 0; i < bucket.words.length; i++) {
          final rank = bucket.ranks[i];
          final limit = best != null && rank < bestRank
              ? bestDistance
              : bestDistance - 1;
          if (limit < gap) continue;
          final distance = _rows.distance(word, bucket.words[i], limit);
          if (distance > limit) continue;
          best = bucket.words[i];
          bestDistance = distance;
          bestRank = rank;
        }
      }
    }
    return best;
  }

  /// [known] indexed by first letter and length, each with its rank in
  /// [known]'s order.
  static Map<int, Map<int, _Bucket>> _indexOf(Iterable<String> known) {
    final index = <int, Map<int, _Bucket>>{};
    var rank = 0;
    for (final word in known) {
      if (word.isEmpty) continue;
      index
          .putIfAbsent(word.codeUnitAt(0), () => {})
          .putIfAbsent(word.length, _Bucket.new)
        ..words.add(word)
        ..ranks.add(rank++);
    }
    return index;
  }
}

/// The known words of one first letter and length, in the known words'
/// order, with their ranks in it.
class _Bucket {
  /// The words.
  final List<String> words = [];

  /// The rank of each of [words] among all the known words.
  final List<int> ranks = [];
}

/// The rows of an edit-distance table, kept to compute one distance after
/// another without allocating.
class _EditRows {
  /// The row two letters back, which a swap of neighbours looks back to.
  Int32List _beforePrevious = Int32List(0);

  /// The row one letter back.
  Int32List _previous = Int32List(0);

  /// The row being filled.
  Int32List _current = Int32List(0);

  /// How many letters back a swap of neighbours looks, to the row and
  /// column it started from.
  static const int _swapLookBack = 2;

  /// Edits between [a] and [b], counting a swap of neighbours as one, or
  /// [limit] + 1 once they are known to be more than [limit] apart.
  int distance(String a, String b, int limit) {
    final width = b.length + 1;
    if (_current.length < width) {
      _beforePrevious = Int32List(width);
      _previous = Int32List(width);
      _current = Int32List(width);
    }
    for (var j = 0; j < width; j++) {
      _previous[j] = j;
    }
    for (var i = 1; i <= a.length; i++) {
      final current = _current;
      final previous = _previous;
      final letter = a.codeUnitAt(i - 1);
      current[0] = i;
      var rowMinimum = i;
      for (var j = 1; j < width; j++) {
        final other = b.codeUnitAt(j - 1);
        var value = previous[j - 1] + (letter == other ? 0 : 1);
        final deleted = previous[j] + 1;
        if (deleted < value) value = deleted;
        final inserted = current[j - 1] + 1;
        if (inserted < value) value = inserted;
        if (i >= _swapLookBack &&
            j >= _swapLookBack &&
            letter == b.codeUnitAt(j - _swapLookBack) &&
            a.codeUnitAt(i - _swapLookBack) == other) {
          final swapped = _beforePrevious[j - _swapLookBack] + 1;
          if (swapped < value) value = swapped;
        }
        current[j] = value;
        if (value < rowMinimum) rowMinimum = value;
      }
      if (rowMinimum > limit) return limit + 1;
      final spare = _beforePrevious;
      _beforePrevious = previous;
      _previous = current;
      _current = spare;
    }
    return _previous[b.length];
  }
}
