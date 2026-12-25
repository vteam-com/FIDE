import 'package:flutter/rendering.dart';

/// A render box showing only some of its children, such as a row hiding
/// the parts that don't fit (`PriorityRow`, `LeadingCenterRow`): it
/// paints, hits and reads out [shownChildren] alone, each at its
/// [BoxParentData] offset.
mixin ShownChildrenRender on RenderBox {
  /// The children painted, hit and read out, in paint order.
  List<RenderBox> get shownChildren;

  /// Puts [child] at [x], centered vertically in this box.
  void placeCentered(RenderBox child, double x) {
    (child.parentData! as BoxParentData).offset = Offset(
      x,
      Alignment.center.alongOffset((size - child.size) as Offset).dy,
    );
  }

  /// Paints [shownChildren] in [context], the box being at [offset].
  void paintShown(PaintingContext context, Offset offset) {
    for (final child in shownChildren) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in shownChildren.reversed) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    shownChildren.forEach(visitor);
  }
}
