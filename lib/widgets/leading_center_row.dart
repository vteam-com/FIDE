import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:fide/widgets/shown_children_render.dart';
import 'package:material_ui/material_ui.dart';

/// The parts of a [LeadingCenterRow], the slots of its children.
enum LeadingCenterRowSlot { leading, center, extra }

/// A row of [leading] at its start and [center] centered in the room left
/// after it, at least [spacing] apart: the title bar's project, then its
/// debug toolbar midway between the project and the panel buttons.
/// [center] keeps its own width; [leading] gives way first as the row
/// narrows. An [extra] after [center], such as what the debug toolbar
/// targets, shows only while [leading] keeps its own width beside both,
/// hiding before [leading] narrows.
class LeadingCenterRow
    extends
        SlottedMultiChildRenderObjectWidget<LeadingCenterRowSlot, RenderBox> {
  /// Creates the row of [leading], then [center] and [extra] in the room
  /// left.
  const LeadingCenterRow({
    super.key,
    required this.leading,
    required this.center,
    this.extra,
    this.spacing = 0,
  });

  /// Centered in the room [leading] leaves, at its own width.
  final Widget center;

  /// After [center], at its own width, shown only while [leading] keeps
  /// its own width beside both.
  final Widget? extra;

  /// At the row's start, at most the width [center] leaves it.
  final Widget leading;

  /// Least gap between the parts.
  final double spacing;

  @override
  Iterable<LeadingCenterRowSlot> get slots => LeadingCenterRowSlot.values;

  @override
  Widget? childForSlot(LeadingCenterRowSlot slot) => switch (slot) {
    LeadingCenterRowSlot.leading => leading,
    LeadingCenterRowSlot.center => center,
    LeadingCenterRowSlot.extra => extra,
  };

  @override
  SlottedContainerRenderObjectMixin<LeadingCenterRowSlot, RenderBox>
  createRenderObject(BuildContext context) => _RenderLeadingCenterRow(spacing);

  @override
  void updateRenderObject(
    BuildContext context,
    SlottedContainerRenderObjectMixin<LeadingCenterRowSlot, RenderBox>
    renderObject,
  ) {
    (renderObject as _RenderLeadingCenterRow).spacing = spacing;
  }
}

/// Lays out a [LeadingCenterRow]: the center first, at its own width, then
/// the leading part in what it leaves, then the extra when the leading
/// part keeps its width beside it, then the center and the extra midway
/// in the room after the leading part.
class _RenderLeadingCenterRow extends RenderBox
    with
        SlottedContainerRenderObjectMixin<LeadingCenterRowSlot, RenderBox>,
        ShownChildrenRender {
  _RenderLeadingCenterRow(this._spacing);

  /// Whether the extra shows, as the last layout decided.
  bool _showsExtra = false;

  double _spacing;

  /// Least gap between the parts.
  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  RenderBox get _center => childForSlot(LeadingCenterRowSlot.center)!;

  RenderBox? get _extra => childForSlot(LeadingCenterRowSlot.extra);

  RenderBox get _leading => childForSlot(LeadingCenterRowSlot.leading)!;

  @override
  List<RenderBox> get shownChildren => [
    _leading,
    _center,
    if (_showsExtra) ?_extra,
  ];

  @override
  void performLayout() {
    size = constraints.biggest;
    final heightOnly = BoxConstraints(maxHeight: size.height);
    final center = _center;
    final leading = _leading;
    final extra = _extra;
    center.layout(heightOnly, parentUsesSize: true);
    extra?.layout(heightOnly, parentUsesSize: true);
    final gap = center.size.width == 0 ? 0.0 : _spacing;
    leading.layout(
      heightOnly.copyWith(
        maxWidth: math.max(0.0, size.width - center.size.width - gap),
      ),
      parentUsesSize: true,
    );
    final start = leading.size.width + gap;
    final extraWidth = extra == null ? 0.0 : _spacing + extra.size.width;
    _showsExtra =
        extra != null && start + center.size.width + extraWidth <= size.width;
    final shownWidth = center.size.width + (_showsExtra ? extraWidth : 0);
    final free = math.max(0.0, size.width - start - shownWidth);
    final centerX = start + Alignment.center.alongOffset(Offset(free, 0)).dx;
    _place(leading, 0);
    _place(center, centerX);
    if (extra != null) _place(extra, centerX + center.size.width + _spacing);
  }

  /// Puts [child] at [x], centered vertically.
  void _place(RenderBox child, double x) {
    (child.parentData! as BoxParentData).offset = Offset(
      x,
      Alignment.center.alongOffset((size - child.size) as Offset).dy,
    );
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) =>
      paintShown(context, offset);
}
