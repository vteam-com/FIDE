import 'package:fide/constants/constants.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

part 'panel_surface.gap.dart';
part 'panel_surface.outline.dart';
part 'panel_surface.piece.dart';
part 'panel_surface.render.dart';
part 'panel_surface.render_gap.dart';

/// The surface of a side panel's content, on a clear island: painted
/// everywhere but in the [PanelSurfaceGap]s inside it, which it leaves
/// clear, with rounded corners on each side, so the workspace gradient
/// shows through, as between two islands.
///
/// Each piece is traced in the [PanelSurfaceOutline]'s color, so the
/// active panel's outline goes around each pane, never across a gap; it
/// stays open where the surface meets another one, [joinsAbove] or
/// [joinsBelow].
///
/// A gap spans the surface's width; no repaint boundary may stand between
/// the surface and a gap, so a gap moving repaints the surface.
class PanelSurface extends SingleChildRenderObjectWidget {
  /// Creates the surface behind [child].
  const PanelSurface({
    super.key,
    super.child,
    this.joinsAbove = false,
    this.joinsBelow = false,
  });

  /// Whether another surface continues this one right above it, so the
  /// outline leaves its top edge open.
  final bool joinsAbove;

  /// Whether another surface continues this one right below it, so the
  /// outline leaves its bottom edge open.
  final bool joinsBelow;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPanelSurface(
    Theme.of(context).colorScheme.surfaceContainerLow,
    outline: PanelSurfaceOutline.of(context),
    joinsAbove: joinsAbove,
    joinsBelow: joinsBelow,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderPanelSurface)
      ..color = Theme.of(context).colorScheme.surfaceContainerLow
      ..outline = PanelSurfaceOutline.of(context)
      ..joinsAbove = joinsAbove
      ..joinsBelow = joinsBelow;
  }
}
