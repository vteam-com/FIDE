import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The slots of a [LeadingCenterRow].
enum _Slot { leading, center }

/// A row of [leading] at its start and [center] centered in the room left
/// after it, at least [spacing] apart: the title bar's project, then its
/// debug toolbar midway between the project and the panel buttons.
/// [center] keeps its own width; [leading] gives way first as the row
/// narrows.
class LeadingCenterRow extends StatelessWidget {
  /// Creates the row of [leading], then [center] in the room left.
  const LeadingCenterRow({
    super.key,
    required this.leading,
    required this.center,
    this.spacing = 0,
  });

  /// Centered in the room [leading] leaves, at its own width.
  final Widget center;

  /// At the row's start, at most the width [center] leaves it.
  final Widget leading;

  /// Least gap between [leading] and [center].
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return CustomMultiChildLayout(
      delegate: _LeadingCenterDelegate(spacing),
      children: [
        LayoutId(id: _Slot.leading, child: leading),
        LayoutId(id: _Slot.center, child: center),
      ],
    );
  }
}

/// Lays out a [LeadingCenterRow]: [_Slot.center] first, at its own width,
/// then [_Slot.leading] in what it leaves, then [_Slot.center] midway in
/// the room after [_Slot.leading].
class _LeadingCenterDelegate extends MultiChildLayoutDelegate {
  _LeadingCenterDelegate(this.spacing);

  /// Least gap between the two.
  final double spacing;

  @override
  void performLayout(Size size) {
    final heightOnly = BoxConstraints(maxHeight: size.height);
    final center = layoutChild(_Slot.center, heightOnly);
    final gap = center.width == 0 ? 0.0 : spacing;
    final leading = layoutChild(
      _Slot.leading,
      heightOnly.copyWith(
        maxWidth: math.max(0.0, size.width - center.width - gap),
      ),
    );
    positionChild(
      _Slot.leading,
      Offset(0, Alignment.center.alongOffset((size - leading) as Offset).dy),
    );
    final start = leading.width + gap;
    final free = Offset(
      math.max(0.0, size.width - start - center.width),
      size.height - center.height,
    );
    positionChild(
      _Slot.center,
      Alignment.center.alongOffset(free) + Offset(start, 0),
    );
  }

  @override
  bool shouldRelayout(_LeadingCenterDelegate oldDelegate) =>
      oldDelegate.spacing != spacing;
}
