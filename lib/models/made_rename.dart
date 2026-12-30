/// A declaration given another name since the last commit, its uses maybe
/// left on the old one.
class MadeRename {
  /// Creates the rename of [from], declared in [container], to [to], a
  /// named parameter's when [isParameter].
  const MadeRename(
    this.from,
    this.to, {
    this.container,
    this.isParameter = false,
  });

  /// The name it had.
  final String from;

  /// The name it has now.
  final String to;

  /// What declares it: its type for a member, its function or constructor
  /// (`Product`, `Product.named`, `Cart.add`) for a named parameter; null
  /// at the top level.
  final String? container;

  /// Whether it is a named parameter, which calls name.
  final bool isParameter;

  @override
  bool operator ==(Object other) =>
      other is MadeRename &&
      other.from == from &&
      other.to == to &&
      other.container == container &&
      other.isParameter == isParameter;

  @override
  int get hashCode => Object.hash(from, to, container, isParameter);

  @override
  String toString() =>
      '${container == null ? '' : '$container.'}$from → $to'
      '${isParameter ? ' (parameter)' : ''}';
}
