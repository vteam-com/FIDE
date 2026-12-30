/// Groups and counts the items of a list, as most lists by file, kind or
/// name are.
extension Grouping<T> on Iterable<T> {
  /// The items by what [keyOf] tells of each, the keys and the items of
  /// each in the order first seen.
  Map<K, List<T>> groupedBy<K>(K Function(T item) keyOf) {
    final groups = <K, List<T>>{};
    for (final item in this) {
      (groups[keyOf(item)] ??= []).add(item);
    }
    return groups;
  }

  /// How many times each item is there, in the order first seen.
  Map<T, int> get tallied {
    final counts = <T, int>{};
    forEach(counts.tally);
    return counts;
  }
}

/// Counts as items are met, where they make no list to count at once.
extension Tally<K> on Map<K, int> {
  /// Counts [amount] more of [key].
  void tally(K key, [int amount = 1]) =>
      update(key, (count) => count + amount, ifAbsent: () => amount);
}
