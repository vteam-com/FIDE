/// Adding or removing an element by whether the set holds it, as a list
/// opens and closes its rows.
extension SetToggle<T> on Set<T> {
  /// Removes [element] when the set holds it, else adds it.
  void toggle(T element) {
    if (!remove(element)) add(element);
  }
}
