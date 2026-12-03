import 'dart:async';
import 'dart:math' as math;

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_focus.dart';
import 'package:fide/models/architecture_graph.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/center/architecture/architecture_canvas.dart';
import 'package:fide/panels/center/architecture/architecture_details.dart';
import 'package:fide/providers/architecture_edge_style_notifier.dart';
import 'package:fide/providers/architecture_orientation_notifier.dart';
import 'package:fide/providers/architecture_providers.dart';
import 'package:fide/providers/editor_navigation.dart';
import 'package:fide/widget_services/center_view_close_button.dart';
import 'package:fide/widget_services/project_refresh_button.dart';
import 'package:fide/widgets/app_text_field.dart';
import 'package:fide/widgets/choice_buttons.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/compact_toggle_button.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/pane_divider.dart';
import 'package:fide/widgets/project_analysis_view.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:fide/widgets/zoom_buttons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown in the center panel to explore the open project's architecture
/// as fCheck layers it: every Dart file in its layer, linked to the files
/// it imports.
///
/// Hovering or selecting a file highlights what it imports and what
/// imports it; the selected file's details list both, each a jump to that
/// file in the graph or to its source. Double-clicking a file opens it.
/// The toolbar arranges the files in fCheck's file layers, top down or
/// left to right, or in its folder layers, finds a file,
/// zooms, fits the graph to the view, and shows or hides the imports away
/// from the focused file; saving a file lays the graph out again from the
/// new analysis.
class ArchitecturePanel extends ConsumerStatefulWidget {
  /// Creates the view of the open project's architecture.
  const ArchitecturePanel({super.key});

  @override
  ConsumerState<ArchitecturePanel> createState() => _ArchitecturePanelState();
}

class _ArchitecturePanelState extends ConsumerState<ArchitecturePanel>
    with SingleTickerProviderStateMixin {
  /// Glides the view from one zoom and pan to another.
  late final AnimationController _glide = AnimationController(
    vsync: this,
    duration: AppDuration.graphPan,
  )..addListener(_onGlide);

  /// The zoom and pan [_glide] moves through; null before the first glide.
  Animation<Matrix4>? _glideAnimation;

  /// The project and orientation the view was last framed for, so it
  /// frames once for each, not after each re-analysis.
  (String, ArchitectureOrientation)? _framed;

  /// The folders open in the folder layers, by path in fCheck's folder
  /// layers; null until the first folder layers, which open the top
  /// folder alone.
  Set<String>? _expanded;

  /// The files matching the Find File box, kept while the graph and the
  /// box's text stay the same so each file is matched once.
  ArchitectureFocus? _filter;

  /// The folder layers last laid out, with what they were laid out for,
  /// reused while those stay the same.
  ({
    ArchitectureGraph graph,
    Set<String> open,
    ArchitectureEdgeStyle style,
    ArchitectureLayout layout,
  })?
  _folderLayout;

  /// The layout last shown, which the glides after a frame go by.
  ArchitectureLayout? _shown;

  /// The file under the pointer, null for none; only the graph listens,
  /// so hovering rebuilds neither the toolbar nor the details.
  final ValueNotifier<String?> _hovered = ValueNotifier(null);

  /// The file the pointer is in as the hover events come, handed to
  /// [_hovered] once they are all in.
  String? _pointed;

  /// The Find File box's text, filtering the files.
  final TextEditingController _query = TextEditingController();

  /// The selected file, whose details show; null for none.
  String? _selected;

  /// Whether every import is drawn, or only the focused file's.
  bool _showAllImports = true;

  /// Zoom and pan of the graph.
  final TransformationController _transformation = TransformationController();

  /// Size of the graph's viewport in the last layout.
  Size _viewport = Size.zero;

  @override
  void initState() {
    super.initState();
    ref.read(architectureOrientationProvider.notifier).load();
    ref.read(architectureEdgeStyleProvider.notifier).load();
  }

  @override
  void dispose() {
    _glide.dispose();
    _hovered.dispose();
    _query.dispose();
    _transformation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ProjectAnalysisView(
      analysis: ref.watch(architectureLayoutProvider),
      builder: (layout) => layout == null || layout.graph.files.isEmpty
          ? const EmptyState(
              icon: Icons.account_tree_outlined,
              message: 'No Dart files import one another yet',
            )
          : _view(layout),
    );
  }

  /// Glides to [scale], the graph's top left corner at [offset] in the
  /// view.
  void _glideTo(Offset offset, double scale) {
    _glideAnimation = Matrix4Tween(
      begin: _transformation.value,
      end: Matrix4.identity()
        ..translateByDouble(offset.dx, offset.dy, 0, 1)
        ..scaleByDouble(scale, scale, scale, 1),
    ).animate(CurvedAnimation(parent: _glide, curve: Curves.easeOut));
    _glide.forward(from: 0);
  }

  /// Glides to [layout] whole, centered, at most at actual size.
  void _fit(ArchitectureLayout layout) {
    final size = layout.size;
    if (_viewport.isEmpty || size.isEmpty) return;
    final scale = math
        .min(_viewport.width / size.width, _viewport.height / size.height)
        .clamp(ArchitectureCanvas.minScale, AppZoom.actualSize);
    // Centered, or from the top left when larger than the view
    final fitted = Alignment.center.inscribe(
      size * scale,
      Offset.zero & _viewport,
    );
    _glideTo(Offset(math.max(0, fitted.left), math.max(0, fitted.top)), scale);
  }

  /// Selects the first file matching the Find File box, and shows it.
  void _findFirst(ArchitectureLayout layout) {
    final matches = _filterOf(layout.graph).matches;
    if (matches.isNotEmpty) _select(layout, matches.first, reveal: true);
  }

  /// The files of [graph] matching the Find File box.
  ArchitectureFocus _filterOf(ArchitectureGraph graph) {
    if (_filter case final filter?
        when filter.graph == graph && filter.query == _query.text) {
      return filter;
    }
    return _filter = ArchitectureFocus(graph, query: _query.text);
  }

  /// Frames [layout] the first time its project shows in its orientation:
  /// around the [selected] file, kept in view when the orientation
  /// changes, else whole.
  void _frameOnce(ArchitectureLayout layout, String? selected) {
    final key = (layout.graph.rootPath, layout.orientation);
    if (_framed == key) return;
    _framed = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      selected == null ? _fit(layout) : _reveal(layout, selected);
    });
  }

  /// Moves the view along the running glide.
  void _onGlide() {
    if (_glideAnimation case final animation?) {
      _transformation.value = animation.value;
    }
  }

  /// Focuses [file] while the pointer is inside it, and lets go of it
  /// when the pointer leaves it.
  void _onHover(String file, bool isInside) {
    if (isInside) {
      _pointed = file;
    } else if (_pointed == file) {
      _pointed = null;
    }
    // Moving from one file to the next leaves one and enters the other in
    // a row: focus the next file at once, not nothing in between
    scheduleMicrotask(() {
      if (mounted) _hovered.value = _pointed;
    });
  }

  /// Opens [file] in the editor; closing it returns to this view.
  void _open(String file) => openFile(ref, file);

  /// The buttons picking how the files are arranged: fCheck's file layers
  /// top down or left to right, or its folder layers.
  Widget _arrangementButtons() => ChoiceButtons<ArchitectureOrientation>(
    values: ArchitectureOrientation.values,
    selected: ref.watch(architectureOrientationProvider),
    icon: (arrangement) => Icon(switch (arrangement) {
      ArchitectureOrientation.topDown => Icons.view_agenda_outlined,
      ArchitectureOrientation.leftToRight => Icons.view_week_outlined,
      ArchitectureOrientation.folders => Icons.folder_outlined,
    }),
    label: (arrangement) => switch (arrangement) {
      ArchitectureOrientation.topDown => 'File layers, top down',
      ArchitectureOrientation.leftToRight => 'File layers, left to right',
      ArchitectureOrientation.folders =>
        'Folder layers: folders nested as in the project, upward imports '
            'flagged',
    },
    onSelected: ref.read(architectureOrientationProvider.notifier).select,
  );

  /// Glides to [file] in [layout], centered, at least at actual size.
  void _reveal(ArchitectureLayout layout, String file) {
    final rect = layout.nodes[file];
    if (rect == null) return;
    final scale = math.max(
      _transformation.value.getMaxScaleOnAxis(),
      AppZoom.actualSize,
    );
    _glideTo(_viewport.center(Offset.zero) - rect.center * scale, scale);
  }

  /// Selects [file], or clears the selection with null; [reveal] also
  /// glides to it.
  void _select(ArchitectureLayout layout, String? file, {bool reveal = false}) {
    setState(() {
      _selected = file;
      // A file shown in the folder layers opens the folders holding it
      if (reveal && file != null && !layout.nodes.containsKey(file)) {
        _expanded = {...?_expanded, ...?layout.graph.foldersHolding[file]};
      }
    });
    if (!reveal || file == null) return;
    // After the frame: opening the details narrows the graph's viewport,
    // and opening folders lays the graph out again
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reveal(_shown ?? layout, file);
    });
  }

  /// Expands the folder at [path] of the folder layers, or collapses it.
  void _toggleFolder(String path) => setState(() {
    final expanded = {...?_expanded};
    if (!expanded.remove(path)) expanded.add(path);
    _expanded = expanded;
  });

  /// The buttons picking how the folder layers draw their edges: elbows
  /// or curves.
  Widget _edgeStyleButtons() => ChoiceButtons<ArchitectureEdgeStyle>(
    values: ArchitectureEdgeStyle.values,
    selected: ref.watch(architectureEdgeStyleProvider),
    icon: (style) => Icon(switch (style) {
      ArchitectureEdgeStyle.elbows => Icons.subdirectory_arrow_right,
      ArchitectureEdgeStyle.curves => Icons.gesture,
    }),
    label: (style) => switch (style) {
      ArchitectureEdgeStyle.elbows => 'Elbow edges',
      ArchitectureEdgeStyle.curves => 'Curved edges',
    },
    onSelected: ref.read(architectureEdgeStyleProvider.notifier).select,
  );

  /// [layout], or, in the folder layers, its graph laid out with the
  /// folders open: those the user opened, and those holding the files
  /// matching the Find File box.
  ArchitectureLayout _arranged(ArchitectureLayout layout) {
    if (layout.orientation != ArchitectureOrientation.folders) return layout;
    final graph = layout.graph;
    final expanded = _expanded ??= {?graph.folderLayers.root?.path};
    final open = {
      ...expanded,
      if (_query.text.isNotEmpty)
        for (final file in _filterOf(graph).matches)
          ...?graph.foldersHolding[file],
    };
    final style = ref.watch(architectureEdgeStyleProvider);
    if (_folderLayout case final last?
        when last.graph == graph &&
            last.style == style &&
            setEquals(last.open, open)) {
      return last.layout;
    }
    final arranged = ArchitectureLayout(
      graph,
      orientation: ArchitectureOrientation.folders,
      expanded: open,
      edgeStyle: style,
    );
    _folderLayout = (graph: graph, open: open, style: style, layout: arranged);
    return arranged;
  }

  /// The project's name and size, the Find File box and the view's
  /// buttons.
  Widget _toolbar(ArchitectureLayout layout) {
    final graph = layout.graph;
    // As the editor's header: inset on the left only, so the last button
    // ends at the right edge
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.medium),
      child: Row(
        spacing: AppSpacing.medium,
        children: [
          // The title with the counts, and the Find File box share the room
          // left, giving way on a narrow view; the box sits against the
          // buttons
          Expanded(
            child: Row(
              spacing: AppSpacing.medium,
              children: [
                Flexible(
                  child: Text(
                    AppStrings.architecture,
                    style: AppTextStyle.title,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                Flexible(
                  child: Text(
                    [
                      graph.files.length.count(AppStrings.file2),
                      graph.edgeCount.count('import'),
                      if (graph.isLayered)
                        graph.layerNumbers.length.count(AppStrings.layer),
                    ].join(' • '),
                    style: AppTextStyle.secondary(context),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                if (!graph.isLayered)
                  Flexible(
                    child: StatusIndicator.tone(
                      StatusTone.warning,
                      label: 'Import cycles: fCheck could not layer the files',
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSize.architectureFindWidth,
                ),
                child: AppTextField(
                  controller: _query,
                  hintText: 'Find file…',
                  icon: Icons.search,
                  clearable: true,
                  // Typing shows the matches in place of the selection's
                  // files
                  onChanged: (_) => setState(() => _selected = null),
                  onCleared: () => setState(() {}),
                  onSubmitted: (_) => _findFirst(layout),
                ),
              ),
            ),
          ),
          _arrangementButtons(),
          if (layout.orientation == ArchitectureOrientation.folders)
            _edgeStyleButtons(),
          CompactToggleButton.header(
            icon: Icons.polyline_outlined,
            tooltip: 'Every import',
            isOn: _showAllImports,
            onChanged: (on) => setState(() => _showAllImports = on),
          ),
          ZoomButtons.canvas(
            controller: _transformation,
            onZoomOut: () => _zoomBy(1 / AppZoom.canvasStep),
            onZoomIn: () => _zoomBy(AppZoom.canvasStep),
          ),
          CompactIconButton.header(
            icon: Icons.fit_screen_outlined,
            tooltip: 'Fit to View',
            onPressed: () => _fit(layout),
          ),
          // The graph is drawn from the project overview's analysis
          const ProjectRefreshButton(),
          const CenterViewCloseButton.header(),
        ],
      ),
    );
  }

  /// The toolbar over the graph of [layout], the selected file's details
  /// beside it.
  Widget _view(ArchitectureLayout analyzed) {
    final layout = _shown = _arranged(analyzed);
    // A file gone after a re-analysis is no longer selected; one in a
    // closed folder stays selected
    final selected = layout.graph.layers.containsKey(_selected)
        ? _selected
        : null;
    return Column(
      children: [
        HeaderBar.top(child: _toolbar(layout)),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (_ /*context*/, constraints) {
                    _viewport = constraints.biggest;
                    _frameOnce(layout, selected);
                    return ArchitectureCanvas(
                      layout: layout,
                      filter: _filterOf(layout.graph),
                      hovered: _hovered,
                      controller: _transformation,
                      selected: selected,
                      showAllImports: _showAllImports,
                      onHover: _onHover,
                      onSelect: (file) => _select(layout, file),
                      onOpen: _open,
                      onToggleFolder: _toggleFolder,
                      onInteractionStart: _glide.stop,
                    );
                  },
                ),
              ),
              if (selected != null) ...[
                const PaneDivider(),
                SizedBox(
                  width: AppSize.architectureDetailsWidth,
                  child: ArchitectureDetails(
                    graph: layout.graph,
                    file: selected,
                    onSelect: (file) => _select(layout, file, reveal: true),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Zooms by [factor] around the middle of the view.
  void _zoomBy(double factor) {
    final current = _transformation.value.getMaxScaleOnAxis();
    final scale = (current * factor).clamp(
      ArchitectureCanvas.minScale,
      ArchitectureCanvas.maxScale,
    );
    final translation = _transformation.value.getTranslation();
    final offset = Offset(translation.x, translation.y);
    // The point of the graph in the middle of the view stays there
    final center = _viewport.center(Offset.zero);
    _glideTo(center - (center - offset) * (scale / current), scale);
  }
}
