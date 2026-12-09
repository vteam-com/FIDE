part of 'panel_surface.dart';

/// A strip across a [PanelSurface] that the surface leaves clear, such as
/// the splitter between a `VerticalSplit`'s panes.
class PanelSurfaceGap extends SingleChildRenderObjectWidget {
  /// Creates the clear strip around [child].
  const PanelSurfaceGap({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPanelSurfaceGap();
}
