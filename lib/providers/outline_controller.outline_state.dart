part of 'outline_controller.dart';

/// The outline of one file as its project tree row shows it: its entries,
/// the cursor line highlighting them, and the consumers of the selected
/// entry.
@immutable
class OutlineState {
  /// Before the first parse.
  static final OutlineState loading = OutlineState(isLoading: true);

  /// Value of [cursorLine] while the cursor hasn't moved yet.
  static const int noCursorLine = -1;

  /// The outline's entries in file order.
  final List<OutlineNode> nodes;

  /// Whether a parse is running.
  final bool isLoading;

  /// Why the last parse failed; empty when it didn't.
  final String error;

  /// The editor's cursor line, or [noCursorLine].
  final int cursorLine;

  /// The selected entry whose consumers are shown, if any.
  final OutlineNode? countedNode;

  /// Uses of [countedNode]; null while they are being found.
  final List<SearchResult>? consumers;

  /// Whether [countedNode] is being renamed.
  final bool isRenaming;

  /// The widget-tree entry being edited, if any.
  final OutlineNode? editedWidget;

  /// Creates an outline state.
  OutlineState({
    this.nodes = const [],
    this.isLoading = false,
    this.error = '',
    this.cursorLine = noCursorLine,
    this.countedNode,
    this.consumers,
    this.isRenaming = false,
    this.editedWidget,
  });

  /// Whether an entry is being renamed or edited, so no other edit starts.
  bool get isEditing => isRenaming || editedWidget != null;

  /// Whether the outline is at work: an entry being renamed or edited, or
  /// the counted entry's consumers being found.
  bool get isBusy => isEditing || (countedNode != null && consumers == null);

  /// The consumers of [node] once found, or null while they are being
  /// found or when [node] isn't the counted entry.
  List<SearchResult>? consumersOf(OutlineNode node) =>
      isCounted(node) ? consumers : null;

  /// Whether [node] is the entry whose consumers are shown.
  bool isCounted(OutlineNode node) => node.isSameAs(countedNode);

  /// Where each entry ends and what it is nested in, shared by the states
  /// holding the same entries.
  late final OutlineScopes _scopes = OutlineScopes.of(nodes);

  /// The entries the cursor is on or inside, by identity.
  late final Set<OutlineNode> _highlighted = cursorLine == noCursorLine
      ? const {}
      : (Set<OutlineNode>.identity()
          ..addAll(nodes.where((node) => _scopes.covers(node, cursorLine))));

  /// Whether the cursor is on [node] or inside its scope.
  bool isHighlighted(OutlineNode node) => _highlighted.contains(node);

  /// The innermost entry under the cursor, if any, widget-tree entries
  /// aside: the cursor in a build function's widgets selects the function,
  /// whose consumers are counted.
  late final OutlineNode? selected = nodes
      .where((node) => !node.kind.isWidget && isHighlighted(node))
      .lastOrNull;

  /// The innermost widget-tree entry under the cursor, if any: the widget
  /// the widget menu edits.
  late final OutlineNode? selectedWidget = nodes
      .where((node) => node.kind.isWidget && isHighlighted(node))
      .lastOrNull;

  /// Whether this state shows as [other] does: the same entries, work and
  /// consumers, with the cursor, wherever it is, on the same entries.
  bool showsAs(OutlineState other) =>
      identical(nodes, other.nodes) &&
      isLoading == other.isLoading &&
      error == other.error &&
      identical(countedNode, other.countedNode) &&
      identical(consumers, other.consumers) &&
      isRenaming == other.isRenaming &&
      identical(editedWidget, other.editedWidget) &&
      _highlighted.length == other._highlighted.length &&
      _highlighted.containsAll(other._highlighted);

  /// The entry [node] is nested in, such as a method's class; null for a
  /// top-level entry.
  OutlineNode? parentOf(OutlineNode node) => _scopes.parentOf(node);

  /// The class [node] is or is a member of; null for anything else, such
  /// as a top-level function.
  OutlineNode? classOf(OutlineNode node) {
    for (OutlineNode? entry = node; entry != null; entry = parentOf(entry)) {
      if (entry.kind == OutlineKind.dartClass) return entry;
    }
    return null;
  }

  /// The entries a file tree shows, each with the count of widgets folded
  /// under it: every declaration, heading and key, and only the widget
  /// tree of the [selected] declaration, so the outline stays short and
  /// the cursor unfolds the tree it is in.
  late final List<({OutlineNode node, int foldedWidgets})> shownNodes =
      _shownNodes();

  /// Works out [shownNodes].
  List<({OutlineNode node, int foldedWidgets})> _shownNodes() {
    final selected = this.selected;
    final shown = <OutlineNode>[];
    final folded = <int>[];
    // Whether the widgets met belong to the selected declaration
    var isUnfolded = true;
    for (final node in nodes) {
      if (!node.kind.isWidget) {
        isUnfolded = node.isSameAs(selected);
      } else if (!isUnfolded && shown.isNotEmpty) {
        // The owner was the last entry shown: its widgets stay folded
        folded.last++;
        continue;
      }
      shown.add(node);
      folded.add(0);
    }
    return [
      for (var i = 0; i < shown.length; i++)
        (node: shown[i], foldedWidgets: folded[i]),
    ];
  }

  /// A copy with the given fields replaced; [countedNode], [consumers]
  /// and [editedWidget] are replaced by [counted], [found] and [edited]
  /// when given, as they can become null.
  OutlineState copyWith({
    List<OutlineNode>? nodes,
    bool? isLoading,
    String? error,
    int? cursorLine,
    ({OutlineNode? node})? counted,
    ({List<SearchResult>? uses})? found,
    bool? isRenaming,
    ({OutlineNode? node})? edited,
  }) {
    return OutlineState(
      nodes: nodes ?? this.nodes,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
      cursorLine: cursorLine ?? this.cursorLine,
      countedNode: counted == null ? countedNode : counted.node,
      consumers: found == null ? consumers : found.uses,
      isRenaming: isRenaming ?? this.isRenaming,
      editedWidget: edited == null ? editedWidget : edited.node,
    );
  }
}
