part of 'split_panes.dart';

/// Stacks panes and the gaps between them, alternating, pane first: a
/// folded pane takes its header; each open pane is laid out up to its
/// share of the rest, by its weight; one never dragged coming back shorter
/// keeps its height, and the others share what it left, until every open
/// pane fills its share; what no pane fills is shared by the open ones,
/// stretched. A dragged pane, one with a weight, fills its share as
/// dragged, however little it shows.
class _RenderSplitPanes extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, MultiChildLayoutParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, MultiChildLayoutParentData> {
  _RenderSplitPanes(this._opens, this._weights);

  /// Each pane's height in the last layout.
  List<double> _heights = const [];

  List<double?> _weights;

  List<bool> _opens;

  /// Whether each pane is open, rather than folded to its header.
  set opens(List<bool> value) {
    if (listEquals(value, _opens)) return;
    _opens = value;
    markNeedsLayout();
  }

  /// Each pane's share of the height the open panes share; null for a
  /// pane never dragged, which takes an even share.
  set weights(List<double?> value) {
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
  /// sides are open: the open pane on the side the gap leaves grows, and
  /// the open panes on the side it goes to give the room, the nearest
  /// first, each down to its least height; returns every open pane's
  /// share at the height it shows, so each keeps it as dragged, null for
  /// the folded ones, or null when the gap can't move.
  List<double?>? drag(int below, double delta) {
    final above = below - 1;
    if (above < 0 || below >= _heights.length) return null;
    if (!_opens[above] || !_opens[below]) return null;
    final heights = [..._heights];
    final growing = delta > 0 ? above : below;
    // The panes giving the room, the nearest to the gap first
    final giving = delta > 0
        ? [for (var i = below; i < heights.length; i++) i]
        : [for (var i = above; i >= 0; i--) i];
    var wanted = delta.abs();
    for (final i in giving) {
      if (wanted <= 0) break;
      if (!_opens[i]) continue;
      // A pane already under the least height keeps what it has
      final least = math.min(AppSize.splitPaneMinHeight, heights[i]);
      final given = math.min(wanted, heights[i] - least);
      heights[i] -= given;
      heights[growing] += given;
      wanted -= given;
    }
    // Moved now, so drags arriving before the next layout add up
    _heights = heights;
    final open = _sum([
      for (final (index, height) in heights.indexed)
        if (_opens[index]) height,
    ]);
    if (open == 0) return null;
    return [
      for (final (index, height) in heights.indexed)
        _opens[index] ? height / open : null,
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
      if (!fills[i]) heights[i] = _layoutUpTo(panes[i], room);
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
      final shares = _sharesOf(open, left);
      var shrank = false;
      for (final i in open) {
        final share = shares[i]!;
        heights[i] = _layoutUpTo(
          panes[i],
          share,
          // A dragged pane keeps its share as dragged
          fills: _weights[i] != null,
        );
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
    final left = room - _sum(heights);
    final short = [
      for (var i = 0; i < panes.length; i++)
        if (_opens[i] && !fills[i]) i,
    ];
    if (left <= precisionErrorTolerance || short.isEmpty) return;
    final shares = _sharesOf(short, left);
    for (final i in short) {
      heights[i] = _layoutUpTo(panes[i], heights[i] + shares[i]!, fills: true);
    }
  }

  /// Lays out [pane] across the width, up to [maxHeight], all of it when
  /// it [fills]; returns its height.
  double _layoutUpTo(RenderBox pane, double maxHeight, {bool fills = false}) {
    final width = constraints.maxWidth;
    pane.layout(
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        minHeight: fills ? maxHeight : 0,
        maxHeight: maxHeight,
      ),
      parentUsesSize: true,
    );
    return pane.size.height;
  }

  /// Each pane of [indices]' share of [room], by its weight; even shares
  /// when their weights add up to nothing.
  Map<int, double> _sharesOf(List<int> indices, double room) {
    final total = _sum(indices.map(_weightOf));
    return {
      for (final i in indices)
        i: total == 0 ? room / indices.length : room * _weightOf(i) / total,
    };
  }

  /// The sum of [values].
  static double _sum(Iterable<double> values) =>
      values.fold(0.0, (sum, value) => sum + value);

  /// Pane [index]'s weight: an even share when it was never dragged.
  double _weightOf(int index) => _weights[index] ?? 1 / _weights.length;

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
