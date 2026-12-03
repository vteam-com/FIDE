import 'dart:math' as math;

import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_focus.dart';
import 'package:fide/models/architecture_folder_arrangement.dart';
import 'package:fide/models/architecture_graph.dart';
import 'package:fide/panels/center/architecture/architecture_canvas.dart';
import 'package:fide/panels/center/architecture/architecture_hover.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/architecture_edge_style_notifier.dart';
import 'package:fide/providers/architecture_providers.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The Folder tab's Layers view: fCheck's folder layers of the project on
/// the same [ArchitectureCanvas] as the Architecture view, the top folder
/// open at first and the folders holding the file open in the editor, a
/// file opened by pressing it, its imports shown while it is hovered or
/// open; fitted to the panel's width once per project.
class FolderLayersPanel extends ConsumerStatefulWidget {
  /// Creates the view.
  const FolderLayersPanel({super.key});

  @override
  ConsumerState<FolderLayersPanel> createState() => _FolderLayersPanelState();
}

class _FolderLayersPanelState extends ConsumerState<FolderLayersPanel> {
  /// The folders open, and their layout.
  final ArchitectureFolderArrangement _folders =
      ArchitectureFolderArrangement();

  /// The file under the pointer.
  final ArchitectureHover _hovered = ArchitectureHover();

  /// Zoom and pan of the canvas.
  final TransformationController _transformation = TransformationController();

  /// The graph the folders were last fitted to the width for, so they fit
  /// once per project, not after each re-analysis.
  String? _fittedFor;

  /// The file whose folders were last opened, so closing one of them
  /// sticks while the same file stays open.
  String? _openedFor;

  /// No file filtered, the focus of the file hovered or open.
  ArchitectureFocus? _focus;

  @override
  void dispose() {
    _hovered.dispose();
    _transformation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(selectedFileProvider)?.path;
    return ProjectAnalysisView(
      analysis: ref.watch(architectureGraphProvider),
      builder: (graph) => graph == null || graph.files.isEmpty
          ? ArchitectureCanvas.empty
          : _canvas(graph, selected),
    );
  }

  /// The folder layers of [graph], opened down to [selected].
  Widget _canvas(ArchitectureGraph graph, String? selected) {
    // A file not in the graph, such as a test, has no box to show
    final shown = graph.layers.containsKey(selected) ? selected : null;
    if (shown != null && shown != _openedFor) _folders.openTo(graph, shown);
    _openedFor = shown;
    final layout = _folders.layoutOf(
      graph,
      ref.watch(architectureEdgeStyleProvider),
    );
    final focus = _focus?.graph == graph
        ? _focus!
        : _focus = ArchitectureFocus(graph);
    return LayoutBuilder(
      builder: (_ /*context*/, constraints) {
        _fitOnce(graph.rootPath, layout.size.width, constraints.maxWidth);
        return ArchitectureCanvas(
          layout: layout,
          filter: focus,
          hovered: _hovered,
          controller: _transformation,
          selected: shown,
          showAllImports: true,
          onHover: _hovered.onHover,
          onSelect: (file) {
            if (file != null) openFile(ref, file);
          },
          onOpen: (file) => openFile(ref, file),
          onToggleFolder: (path) => setState(() => _folders.toggle(path)),
        );
      },
    );
  }

  /// Once per project, after the frame, zooms out so the graph of [width]
  /// fits the panel's [panelWidth], never past actual size.
  void _fitOnce(String project, double width, double panelWidth) {
    if (_fittedFor == project || width <= 0) return;
    _fittedFor = project;
    final scale = math.max(
      ArchitectureCanvas.minScale,
      math.min(AppZoom.actualSize, panelWidth / width),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _transformation.value = Matrix4.diagonal3Values(scale, scale, 1);
      }
    });
  }
}
