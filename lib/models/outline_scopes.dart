import 'package:fide/models/outline_node.dart';

/// Where each entry of an outline ends and what it is nested in, worked
/// out once per outline in one pass, so telling whether an entry covers a
/// line, or finding its parent, takes no scan of the outline.
class OutlineScopes {
  /// The scopes of [outline], the ordered entries of one file.
  OutlineScopes(this.outline)
    : _endLines = List<int?>.filled(outline.length, null),
      _parents = List<int?>.filled(outline.length, null) {
    // The entries still open at the entry met: each is closed by the
    // first entry after it nested as deeply or less
    final open = <int>[];
    for (var i = 0; i < outline.length; i++) {
      final node = outline[i];
      // A repeated entry is found where it first is, as indexOf would
      _indexOf.putIfAbsent(node, () => i);
      while (open.isNotEmpty && outline[open.last].level >= node.level) {
        _endLines[open.removeLast()] = node.line - 1;
      }
      // The entries left open are nested less deeply: the last holds it
      _parents[i] = open.isEmpty ? null : open.last;
      open.add(i);
    }
  }

  /// The scopes of [outline], worked out once per outline list and
  /// shared by every state holding it.
  factory OutlineScopes.of(List<OutlineNode> outline) =>
      _cache[outline] ??= OutlineScopes(outline);

  /// The scopes worked out, by the outline list they belong to.
  static final Expando<OutlineScopes> _cache = Expando<OutlineScopes>();

  /// The entries, in file order.
  final List<OutlineNode> outline;

  /// Each entry's position in [outline], by identity.
  final Map<OutlineNode, int> _indexOf = Map<OutlineNode, int>.identity();

  /// The last line of each entry's scope, by position; null for an entry
  /// running to the end of the file.
  final List<int?> _endLines;

  /// The position of the entry each entry is nested in; null at top level.
  final List<int?> _parents;

  /// Whether [line] is on [node] or inside its scope: the scope runs to
  /// the line before the next entry nested as deeply or less, or to the
  /// end of the file when there is none. An entry not in [outline] only
  /// covers its own line.
  bool covers(OutlineNode node, int line) {
    if (line == node.line) return true;
    final index = _indexOf[node];
    if (index == null || line < node.line) return false;
    final endLine = _endLines[index];
    return endLine == null || line <= endLine;
  }

  /// The entry [node] is nested in, such as a method's class; null for a
  /// top-level entry or one not in [outline].
  OutlineNode? parentOf(OutlineNode node) {
    final index = _indexOf[node];
    final parent = index == null ? null : _parents[index];
    return parent == null ? null : outline[parent];
  }
}
