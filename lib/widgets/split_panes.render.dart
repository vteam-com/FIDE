part of 'split_panes.dart';

/// Stacks panes and the gaps between them, alternating, pane first: a
/// folded pane takes its header; each open pane is laid out up to its
/// share of the rest, by its weight; one coming back shorter keeps its
/// height, and the others share what it left, until every open pane fills
/// its share; what no pane fills is shared by the open ones, stretched.
class _RenderSplitPanes extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, MultiChildLayoutParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, MultiChildLayoutParentData> {
  _RenderSplitPanes(this._opens, this._weights);

  /// The panes on the two sides of a gap.
  static const int _pairPanes = 2;

  /// Each pane's height in the last layout.
  List<double> _heights = const [];

  /// Whether each pane filled its share in the last layout, rather than
  /// taking less.
  List<bool> _fills = const [];

  List<double> _weights;

  List<bool> _opens;

  /// Whether each pane is open, rather than folded to its header.
  set opens(List<bool> value) {
    if (listEquals(value, _opens)) return;
    _opens = value;
    markNeedsLayout();
  }

  /// Each pane's share of the height the open panes share.
  set weights(List<double> value) {
    if (listEquals(value, _weights)) return;
    _weights = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! MultiChildLayoutParentData) {
      child.parentData = MultiChildLayoutParentData();
    }
  }

  /// Moves the gap above pane [below] by [delta] when the panes on both
  /// sides fill their shares, each kept at least its least height; returns
  /// the open panes' new shares, null for the others, or null when the gap
  /// can't move.
  List<double?>? drag(int below, double delta) {
    final above = below - 1;
    if (above < 0 || below >= _heights.length) return null;
    if (!_fills[above] || !_fills[below]) return null;
    final pair = _heights[above] + _heights[below];
    // Each keeps its least height, or half of the pair when it is shorter
    final least = math.min(AppSize.splitPaneMinHeight, pair / _pairPanes);
    final top = (_heights[above] + delta).clamp(least, pair - least);
    // Moved now, so drags arriving before the next layout add up
    _heights = [..._heights]
      ..[above] = top
      ..[below] = pair - top;
    final open = [
      for (final (index, height) in _heights.indexed)
        if (_fills[index]) height,
    ].fold(0.0, (sum, height) => sum + height);
    if (open == 0) return null;
    return [
      for (final (index, height) in _heights.indexed)
        _fills[index] ? height / open : null,
    ];
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final children = getChildrenAsList();
    // Panes and gaps alternate, a pane first
    final panes = [
      for (final (i, child) in children.indexed)
        if (i.isEven) child,
    ];
    final gaps = [
      for (final (i, child) in children.indexed)
        if (i.isOdd) child,
    ];
    final room = math.max(
      0.0,
      constraints.maxHeight - gaps.length * AppSize.splitterThickness,
    );
    final heights = List.filled(panes.length, 0.0);
    final fills = [for (var i = 0; i < panes.length; i++) _opens[i]];
    // A folded pane takes its header alone
    for (var i = 0; i < panes.length; i++) {
      if (fills[i]) continue;
      panes[i].layout(
        BoxConstraints(minWidth: width, maxWidth: width, maxHeight: room),
        parentUsesSize: true,
      );
      heights[i] = panes[i].size.height;
    }
    // Each round, a pane taking less than its share gives the rest away
    for (var round = 0; round < panes.length; round++) {
      final open = [
        for (var i = 0; i < panes.length; i++)
          if (fills[i]) i,
      ];
      if (open.isEmpty) break;
      var left = room;
      for (var i = 0; i < panes.length; i++) {
        if (!fills[i]) left -= heights[i];
      }
      left = math.max(0.0, left);
      final total = open.fold(0.0, (sum, i) => sum + _weights[i]);
      var shrank = false;
      for (final i in open) {
        final share = total == 0
            ? left / open.length
            : left * _weights[i] / total;
        panes[i].layout(
          BoxConstraints(minWidth: width, maxWidth: width, maxHeight: share),
          parentUsesSize: true,
        );
        heights[i] = panes[i].size.height;
        if (heights[i] < share - precisionErrorTolerance) {
          fills[i] = false;
          shrank = true;
        }
      }
      if (!shrank) break;
    }
    _stretchOpenPanes(panes, heights, room: room, fills: fills);
    var y = 0.0;
    for (var i = 0; i < panes.length; i++) {
      if (i > 0) {
        final gap = gaps[i - 1];
        gap.layout(
          BoxConstraints.tightFor(
            width: width,
            height: AppSize.splitterThickness,
          ),
        );
        (gap.parentData! as MultiChildLayoutParentData).offset = Offset(0, y);
        y += AppSize.splitterThickness;
      }
      (panes[i].parentData! as MultiChildLayoutParentData).offset = Offset(
        0,
        y,
      );
      y += heights[i];
    }
    _heights = heights;
    _fills = fills;
    size = constraints.biggest;
  }

  /// Shares what no pane fills in [room] among the open panes of [panes]
  /// shorter than their share, by weight, stretching them: when no open
  /// pane fills its share, so a folded one gives its room to them.
  void _stretchOpenPanes(
    List<RenderBox> panes,
    List<double> heights, {
    required double room,
    required List<bool> fills,
  }) {
    final left = room - heights.fold(0.0, (sum, height) => sum + height);
    final short = [
      for (var i = 0; i < panes.length; i++)
        if (_opens[i] && !fills[i]) i,
    ];
    if (left <= precisionErrorTolerance || short.isEmpty) return;
    final total = short.fold(0.0, (sum, i) => sum + _weights[i]);
    for (final i in short) {
      heights[i] += total == 0
          ? left / short.length
          : left * _weights[i] / total;
      panes[i].layout(
        BoxConstraints.tightFor(width: panes[i].size.width, height: heights[i]),
        parentUsesSize: true,
      );
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
