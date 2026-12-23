import 'package:fide/widgets/canvas_viewport.dart';
import 'package:material_ui/material_ui.dart';

/// A graph of any size, [child], filling its view, zoomed by a trackpad
/// pinch or the mouse wheel and panned by dragging through [viewport],
/// which is told the view's size; the user's zoom or pan stops a glide.
/// The Architecture view, the Explorer's Layers and the Package
/// Dependencies view are all drawn on one.
class CanvasViewer extends StatelessWidget {
  /// Creates the viewer of [child], zoomed and panned by [viewport].
  const CanvasViewer({
    super.key,
    required this.viewport,
    required this.child,
    this.onLaidOut,
  });

  /// The graph, at its own size.
  final Widget child;

  /// Called on each layout, once [viewport] knows the view's size, such
  /// as to frame a new graph.
  final VoidCallback? onLaidOut;

  /// Zoom and pan of [child].
  final CanvasViewport viewport;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_ /*context*/, constraints) {
      viewport.size = constraints.biggest;
      onLaidOut?.call();
      return InteractiveViewer(
        transformationController: viewport.transformation,
        constrained: false,
        boundaryMargin: const EdgeInsets.all(double.infinity),
        minScale: CanvasViewport.minScale,
        maxScale: CanvasViewport.maxScale,
        onInteractionStart: (_) => viewport.stop(),
        child: child,
      );
    },
  );
}
