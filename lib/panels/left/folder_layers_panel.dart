import 'package:fide/models/architecture_focus.dart';
import 'package:fide/models/architecture_folder_arrangement.dart';
import 'package:fide/models/architecture_graph.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/panels/center/architecture/architecture_canvas.dart';
import 'package:fide/panels/center/architecture/architecture_hover.dart';
import 'package:fide/panels/center/architecture/architecture_viewport.dart';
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
/// open; the view glides to the file open in the editor each time another
/// opens, else fits the panel's width, once per project.
class FolderLayersPanel extends ConsumerStatefulWidget {
  /// Creates the view.
  const FolderLayersPanel({super.key});

  @override
  ConsumerState<FolderLayersPanel> createState() => _FolderLayersPanelState();
}

class _FolderLayersPanelState extends ConsumerState<FolderLayersPanel>
    with SingleTickerProviderStateMixin {
  /// The folders open, and their layout.
  final ArchitectureFolderArrangement _folders =
      ArchitectureFolderArrangement();

  /// The file under the pointer.
  final ArchitectureHover _hovered = ArchitectureHover();

  /// Zoom and pan of the canvas, gliding to the open file.
  late final ArchitectureViewport _viewport = ArchitectureViewport(vsync: this);

  /// The project and open file the view was last framed for, so it frames
  /// once for each, not after each re-analysis.
  (String, String?)? _framed;

  /// The file whose folders were last opened, so closing one of them
  /// sticks while the same file stays open.
  String? _openedFor;

  /// No file filtered, the focus of the file hovered or open.
  ArchitectureFocus? _focus;

  @override
  void dispose() {
    _hovered.dispose();
    _viewport.dispose();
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
    final focus = _focus = ArchitectureFocus.reused(_focus, graph);
    return LayoutBuilder(
      builder: (_ /*context*/, constraints) {
        _viewport.size = constraints.biggest;
        _frameOnce(layout, shown);
        return ArchitectureCanvas(
          layout: layout,
          filter: focus,
          hovered: _hovered,
          controller: _viewport.transformation,
          selected: shown,
          showAllImports: true,
          onHover: _hovered.onHover,
          onSelect: (file) {
            if (file != null) openFile(ref.read, file);
          },
          onOpen: (file) => openFile(ref.read, file),
          onToggleFolder: (path) => setState(() => _folders.toggle(path)),
          onInteractionStart: _viewport.stop,
        );
      },
    );
  }

  /// Frames [layout] after the frame, once for each project and [file]
  /// open: around [file], else, for a new project, as wide as the panel.
  void _frameOnce(ArchitectureLayout layout, String? file) {
    final project = layout.graph.rootPath;
    final key = (project, file);
    if (_framed == key) return;
    final isNewProject = _framed?.$1 != project;
    _framed = key;
    // Closing the file keeps the view where it is
    if (file == null && !isNewProject) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      file == null
          ? _viewport.fitWidth(layout)
          : _viewport.reveal(layout, file);
    });
  }
}
