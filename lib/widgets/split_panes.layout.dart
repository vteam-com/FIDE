part of 'split_panes.dart';

/// Lays out the panes of [SplitPanes], each after the gap above it, by
/// [weights], one per pane, those [opens] says folded taking their header.
class _SplitPanesLayout extends MultiChildRenderObjectWidget {
  const _SplitPanesLayout({
    required this.opens,
    required this.weights,
    required super.children,
  });

  /// Whether each pane is open, rather than folded to its header.
  final List<bool> opens;

  /// Each pane's share of the height the open panes share; null for a
  /// pane never dragged.
  final List<double?> weights;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSplitPanes(opens, weights);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderSplitPanes)
      ..opens = opens
      ..weights = weights;
  }
}
