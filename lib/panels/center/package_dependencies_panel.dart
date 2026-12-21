import 'dart:math' as math;

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/package_dependency_graph.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/package_dependency_graph_provider.dart';
import 'package:fide/widget_services/analysis_refresh_button.dart';
import 'package:fide/widget_services/center_view_close_button.dart';
import 'package:fide/widgets/any_image.styled_svg_loader.dart';
import 'package:fide/widgets/canvas_controller.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/facts_label.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/zoom_buttons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Shown in the center panel to explore the open project's packages as
/// fCheck draws them: each direct and dev dependency, the packages it
/// depends on layer by layer, and the platforms each supports, panned by
/// dragging and zoomed by a pinch, the wheel or the toolbar; it opens
/// fitted to its width, as the graph runs long downwards.
class PackageDependenciesPanel extends ConsumerStatefulWidget {
  /// Creates the view of the open project's package dependency graph.
  const PackageDependenciesPanel({super.key});

  @override
  ConsumerState<PackageDependenciesPanel> createState() =>
      _PackageDependenciesPanelState();
}

class _PackageDependenciesPanelState
    extends ConsumerState<PackageDependenciesPanel> {
  /// Zoom and pan of the graph.
  final CanvasController _controller = CanvasController();

  /// The graph last framed, so a new one is framed again once.
  PackageDependencyGraph? _framed;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ProjectAnalysisView(
    analysis: ref.watch(packageDependencyGraphProvider),
    loadingMessage: PackageStrings.drawingPackageDependencies,
    failedAction: PackageStrings.drawThePackageDependencies,
    builder: (graph) => graph == null || graph.size.isEmpty
        ? EmptyState(
            icon: CenterView.packageDependencies.icon,
            message: PackageStrings.noDependencies,
          )
        : _view(graph),
  );

  /// The toolbar over the canvas drawing [graph].
  Widget _view(PackageDependencyGraph graph) => Column(
    children: [
      HeaderBar.toolbar(child: _toolbar(graph)),
      Expanded(
        child: LayoutBuilder(
          builder: (_ /*context*/, constraints) {
            _controller.viewSize = constraints.biggest;
            _frameOnce(graph);
            return InteractiveViewer(
              transformationController: _controller,
              constrained: false,
              minScale: _minScale(graph),
              maxScale: EditorConfig.imagePreviewMaxScale,
              boundaryMargin: const EdgeInsets.all(double.infinity),
              child: SizedBox.fromSize(
                size: graph.size,
                child: SvgPicture(StyledSvgLoader.memory(graph.svg)),
              ),
            );
          },
        ),
      ),
    ],
  );

  /// The view's name and the dependencies counted, then its buttons.
  Widget _toolbar(PackageDependencyGraph graph) {
    final minScale = _minScale(graph);
    const maxScale = EditorConfig.imagePreviewMaxScale;
    return Row(
      spacing: AppSpacing.medium,
      children: [
        Expanded(
          child: FactsLabel(
            CenterView.packageDependencies.label,
            facts: [graph.countsText],
            style: AppTextStyle.title,
          ),
        ),
        ZoomButtons.canvas(
          controller: _controller,
          onZoomOut: () =>
              _controller.zoomOut(minScale: minScale, maxScale: maxScale),
          onZoomIn: () =>
              _controller.zoomIn(minScale: minScale, maxScale: maxScale),
        ),
        CompactIconButton.header(
          icon: Icons.fit_screen_outlined,
          tooltip: QualityStrings.fitToView,
          onPressed: () => _fit(graph, whole: true),
        ),
        AnalysisRefreshButton(packageDependencyGraphProvider),
        const CenterViewCloseButton.header(),
      ],
    );
  }

  /// The least zoom: the whole of [graph] in view, or the image preview's
  /// least when that is smaller still.
  double _minScale(PackageDependencyGraph graph) => math.min(
    _scaleFitting(graph, whole: true),
    EditorConfig.imagePreviewMinScale,
  );

  /// The zoom fitting [graph]'s width in the view, or the whole of it
  /// when [whole]; actual size before the view is laid out.
  double _scaleFitting(PackageDependencyGraph graph, {required bool whole}) {
    final view = _controller.viewSize;
    final size = graph.size;
    if (view.isEmpty) return 1;
    final width = view.width / size.width;
    return whole ? math.min(width, view.height / size.height) : width;
  }

  /// Fits [graph] in the view, at its top: its width, or the whole of
  /// it, centered, when [whole].
  void _fit(PackageDependencyGraph graph, {required bool whole}) {
    final scale = _scaleFitting(graph, whole: whole);
    final placed = Alignment.topCenter.inscribe(
      graph.size * scale,
      Offset.zero & _controller.viewSize,
    );
    _controller.value = CanvasController.placed(placed.topLeft, scale);
  }

  /// Fits a [graph] not framed yet to its width, once laid out.
  void _frameOnce(PackageDependencyGraph graph) {
    if (graph == _framed) return;
    _framed = graph;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fit(graph, whole: false);
    });
  }
}
