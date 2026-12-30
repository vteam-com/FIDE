import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/surface_nesting.dart';
import 'package:flutter/widgets.dart';

/// The only insets an `OutlinedSurface` puts around its content: [insets]
/// for a box in a panel, [AppPadding.nestedBox] for one inside another
/// box ([insetsAt]).
enum SurfacePadding {
  /// Every box of content, as wide as a section's inset
  /// ([AppPadding.panelSections]), so the content of the boxes stacked in
  /// a panel or a page starts at one edge.
  normal(AppPadding.panelContent),

  /// Boxes framing content that brings its own padding, such as a list or
  /// a tile.
  none(EdgeInsets.zero);

  const SurfacePadding(this.insets);

  /// The insets of a box in a panel.
  final EdgeInsets insets;

  /// The insets of a box at [context]: [insets], tightened to
  /// [AppPadding.nestedBox] inside another box; none stays none.
  EdgeInsets insetsAt(BuildContext context) =>
      this != none && SurfaceNesting.isNested(context)
      ? AppPadding.nestedBox
      : insets;
}
