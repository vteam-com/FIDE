import 'package:fide/models/inspector_node.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// The widget tree of the app debugged, indexed once: each widget by its
/// id, its parent, and the widgets each line of the project creates.
@immutable
class InspectorTree {
  /// Indexes the tree under [root].
  InspectorTree(this.root) {
    void visit(InspectorNode node) {
      _byId[node.id] = node;
      if (node.location case final location?) {
        (_byLine[_lineKey(location.path, location.line)] ??= []).add(node);
      }
      for (final child in node.children) {
        _parents[child.id] = node.id;
        visit(child);
      }
    }

    visit(root);
  }

  final Map<String, InspectorNode> _byId = {};

  final Map<String, List<InspectorNode>> _byLine = {};

  final Map<String, String> _parents = {};

  /// The app's root widget.
  final InspectorNode root;

  @override
  int get hashCode => root.hashCode;

  /// The ids of the widgets holding the widget [id], its parent first.
  List<String> ancestorsOf(String id) => [
    for (var parent = _parents[id]; parent != null; parent = _parents[parent])
      parent,
  ];

  /// The widget [id]; null when the tree holds none.
  InspectorNode? byId(String id) => _byId[id];

  /// The widgets line [line] of the file at [path] creates, in the tree's
  /// order; empty when none.
  List<InspectorNode> createdAt(String path, int line) =>
      _byLine[_lineKey(path, line)] ?? const [];

  @override
  bool operator ==(Object other) =>
      other is InspectorTree && other.root == root;

  /// The key of [line] of the file at [path].
  static String _lineKey(String path, int line) => '${p.normalize(path)}:$line';
}
