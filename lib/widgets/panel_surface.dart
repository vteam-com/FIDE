import 'package:fide/constants/constants.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

part 'panel_surface.gap.dart';
part 'panel_surface.render.dart';
part 'panel_surface.render_gap.dart';

/// The surface of a side panel's content, on a clear island: painted
/// everywhere but in the [PanelSurfaceGap]s inside it, which it leaves
/// clear, with rounded corners on each side, so the workspace gradient
/// shows through, as between two islands.
///
/// A gap spans the surface's width; no repaint boundary may stand between
/// the surface and a gap, so a gap moving repaints the surface.
class PanelSurface extends SingleChildRenderObjectWidget {
  /// Creates the surface behind [child].
  const PanelSurface({super.key, super.child});

  /// The corners of an island, and of a surface beside a gap, which
  /// reads as an island's edge.
  static const Radius corner = Radius.circular(AppRadius.large);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPanelSurface(Theme.of(context).colorScheme.surfaceContainerLow);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderPanelSurface).color = Theme.of(context)
        .colorScheme
        .surfaceContainerLow;
  }
}
