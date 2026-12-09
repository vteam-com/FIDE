part of 'repeated_settings_analyzer.dart';

/// Lists every node it visits.
class _NodeLister extends GeneralizingAstVisitor<void> {
  _NodeLister(this.nodes);

  /// The nodes visited, in visiting order.
  final List<AstNode> nodes;

  /// Every node under [root], [root] included.
  static List<AstNode> nodesOf(AstNode root) {
    final nodes = <AstNode>[];
    root.accept(_NodeLister(nodes));
    return nodes;
  }

  @override
  void visitNode(AstNode node) {
    nodes.add(node);
    super.visitNode(node);
  }
}
