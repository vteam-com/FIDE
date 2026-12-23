import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/canvas_viewport.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/zoom_buttons.dart';
import 'package:material_ui/material_ui.dart';

/// A graph view's toolbar buttons zooming it through [viewport]: Zoom
/// Out, the zoom level and Zoom In, then Fit to View showing the graph,
/// of [content] size, whole; alike on every graph.
class CanvasViewportButtons extends StatelessWidget {
  /// Creates the buttons zooming a graph of [content] size.
  const CanvasViewportButtons({
    super.key,
    required this.viewport,
    required this.content,
  });

  /// The size of the graph, fitted by Fit to View.
  final Size content;

  /// Zoom and pan of the graph.
  final CanvasViewport viewport;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: AppSpacing.medium,
    children: [
      ZoomButtons.canvas(
        controller: viewport.transformation,
        onZoomOut: () => viewport.zoomBy(1 / AppZoom.canvasStep),
        onZoomIn: () => viewport.zoomBy(AppZoom.canvasStep),
      ),
      CompactIconButton.header(
        icon: AppIcon.fit,
        tooltip: AppStrings.fitToView,
        onPressed: () => viewport.fit(content),
      ),
    ],
  );
}
