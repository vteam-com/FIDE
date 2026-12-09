part of 'panel_surface.dart';

/// Lays out and paints its child unchanged, and tells the nearest
/// [_RenderPanelSurface] above it to leave its area clear, for as long as
/// it is attached.
class _RenderPanelSurfaceGap extends RenderProxyBox {
  /// The surface leaving this gap clear; null while detached or with no
  /// surface above.
  _RenderPanelSurface? _surface;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var ancestor = parent;
    var crossesBoundary = false;
    while (ancestor != null && ancestor is! _RenderPanelSurface) {
      crossesBoundary |= ancestor.isRepaintBoundary;
      ancestor = ancestor.parent;
    }
    // The surface must repaint as the gap moves
    assert(
      ancestor == null || !crossesBoundary,
      'A repaint boundary stands between a PanelSurfaceGap and its surface',
    );
    _surface = ancestor as _RenderPanelSurface?;
    _surface?.addGap(this);
  }

  @override
  void detach() {
    _surface?.removeGap(this);
    _surface = null;
    super.detach();
  }
}
