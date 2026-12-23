import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/package_dependency_graph.dart';
import 'package:fide/providers/center_view.dart';
import 'package:fide/providers/package_dependency_graph_provider.dart';
import 'package:fide/widget_services/analysis_refresh_button.dart';
import 'package:fide/widget_services/center_view_close_button.dart';
import 'package:fide/widgets/any_image.styled_svg_loader.dart';
import 'package:fide/widgets/canvas_viewer.dart';
import 'package:fide/widgets/canvas_viewport.dart';
import 'package:fide/widgets/canvas_viewport_buttons.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/facts_label.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Shown in the center panel to explore the open project's packages as
/// fCheck draws them: each direct and dev dependency, the packages it
/// depends on layer by layer, and the platforms each supports, panned by
/// dragging and zoomed by a pinch, the wheel or the toolbar, as the
/// architecture graph is; it opens fitted to its width, as the graph runs
/// long downwards.
class PackageDependenciesPanel extends ConsumerStatefulWidget {
  /// Creates the view of the open project's package dependency graph.
  const PackageDependenciesPanel({super.key});

  @override
  ConsumerState<PackageDependenciesPanel> createState() =>
      _PackageDependenciesPanelState();
}

class _PackageDependenciesPanelState
    extends ConsumerState<PackageDependenciesPanel>
    with SingleTickerProviderStateMixin {
  /// The graph last framed, so a new one is framed again once.
  PackageDependencyGraph? _framed;

  /// Zoom and pan of the graph, gliding to its width or to the whole.
  late final CanvasViewport _viewport = CanvasViewport(vsync: this);

  @override
  void dispose() {
    _viewport.dispose();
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
        child: CanvasViewer(
          viewport: _viewport,
          onLaidOut: () => _frameOnce(graph),
          child: SizedBox.fromSize(
            size: graph.size,
            child: SvgPicture(StyledSvgLoader.memory(graph.svg)),
          ),
        ),
      ),
    ],
  );

  /// The view's name and the dependencies counted, then its buttons.
  Widget _toolbar(PackageDependencyGraph graph) => Row(
    spacing: AppSpacing.medium,
    children: [
      Expanded(
        child: FactsLabel(
          CenterView.packageDependencies.label,
          facts: [graph.countsText],
          style: AppTextStyle.title,
        ),
      ),
      CanvasViewportButtons(viewport: _viewport, content: graph.size),
      AnalysisRefreshButton(packageDependencyGraphProvider),
      const CenterViewCloseButton.header(),
    ],
  );

  /// Fits a [graph] not framed yet to its width, once laid out.
  void _frameOnce(PackageDependencyGraph graph) {
    if (graph == _framed) return;
    _framed = graph;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _viewport.fitWidth(graph.size);
    });
  }
}
