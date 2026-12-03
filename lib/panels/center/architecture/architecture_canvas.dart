import 'dart:math' as math;

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_focus.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/panels/center/architecture/architecture_edge_painter.dart';
import 'package:fide/panels/center/architecture/architecture_node.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/expansion_chevron.dart';
import 'package:fide/widgets/outlined_surface.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:fide/widgets/surface_padding.dart';
import 'package:fide/widgets/tree_row.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The architecture graph of [layout], zoomed by a trackpad pinch or the
/// mouse wheel and panned by dragging: the folder boxes of the folder
/// layers, each header expanding or collapsing its folder and, while
/// hovered, highlighting the folder's dependencies alone, the layer and folder captions, the imports (the upward ones of
/// the folder layers always), and one [ArchitectureNode] per file, highlighted around the
/// [hovered] file, else the [selected] one, else the files matching
/// [filter]. Pressing the background clears the selection.
///
/// Built to stay smooth on large projects: zooming and panning move the
/// graph's painted layers without painting them again; hovering a file
/// rebuilds only the boxes whose look changes and repaints only the
/// focused file's imports.
class ArchitectureCanvas extends StatefulWidget {
  /// Creates the canvas of [layout].
  const ArchitectureCanvas({
    super.key,
    required this.layout,
    required this.filter,
    required this.hovered,
    required this.controller,
    required this.selected,
    required this.showAllImports,
    required this.onHover,
    required this.onSelect,
    required this.onOpen,
    this.onInteractionStart,
    this.onToggleFolder,
  });

  /// Zoom and pan of the canvas.
  final TransformationController controller;

  /// What shows in place of the canvas when no Dart file imports another.
  static const Widget empty = EmptyState(
    icon: Icons.account_tree_outlined,
    message: AppStrings.noImports,
  );

  /// The files matching the Find File box, with no file in focus.
  final ArchitectureFocus filter;

  /// The file under the pointer; null for none.
  final ValueListenable<String?> hovered;

  /// Where each file and caption is.
  final ArchitectureLayout layout;

  /// Largest zoom.
  static const double maxScale = 3;

  /// Smallest zoom, showing a large project whole.
  static const double minScale = 0.05;

  /// Called with a file and true when the pointer enters its box, false
  /// when it leaves.
  final void Function(String file, bool isInside) onHover;

  /// Called when the user starts zooming or panning.
  final VoidCallback? onInteractionStart;

  /// Opens a file in the editor.
  final ValueChanged<String> onOpen;

  /// Selects a file, or clears the selection with null.
  final ValueChanged<String?> onSelect;

  /// Expands or collapses the folder at a path of fCheck's folder layers.
  final ValueChanged<String>? onToggleFolder;

  /// The selected file; null for none.
  final String? selected;

  /// Whether every import is drawn, or only the focused file's.
  final bool showAllImports;
  @override
  State<ArchitectureCanvas> createState() => _ArchitectureCanvasState();

  /// The zoom showing [content] whole in [view], never past actual size;
  /// an infinite [view] side leaves that side out of the fit.
  static double fitScale(Size content, Size view) => math
      .min(view.width / content.width, view.height / content.height)
      .clamp(minScale, AppZoom.actualSize);
}

/// How one file's box looks; a box looking the same is not built again.
typedef _NodeLook = ({ArchitectureRole role, bool isSelected, bool isMatch});

class _ArchitectureCanvasState extends State<ArchitectureCanvas> {
  /// The folder whose header the pointer is over, a path of fCheck's
  /// folder layers; null for none. Only its dependencies' layer listens,
  /// so hovering a folder repaints those alone.
  final ValueNotifier<String?> _hoveredFolder = ValueNotifier(null);

  /// Each file's box as last built, with how it looks, reused while its
  /// look stays the same.
  final Map<String, (_NodeLook, Widget)> _nodes = {};
  @override
  void dispose() {
    _hoveredFolder.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ArchitectureCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    // New boxes for another layout, which may lack some files
    if (oldWidget.layout != widget.layout) _nodes.clear();
  }

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    final theme = Theme.of(context);
    return InteractiveViewer(
      transformationController: widget.controller,
      constrained: false,
      boundaryMargin: const EdgeInsets.all(double.infinity),
      minScale: ArchitectureCanvas.minScale,
      maxScale: ArchitectureCanvas.maxScale,
      onInteractionStart: (_) => widget.onInteractionStart?.call(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onSelect(null),
        // Zooming and panning move this layer without painting it again
        child: RepaintBoundary(
          child: SizedBox.fromSize(
            size: layout.size,
            child: Stack(
              children: [
                for (final folder in layout.folders)
                  Positioned.fromRect(
                    rect: folder.rect,
                    child: OutlinedSurface(
                      padding: SurfacePadding.none,
                      highlight: folder.isInCycle
                          ? StatusTone.error.readableIn(theme.colorScheme)
                          : null,
                      child: const SizedBox.expand(),
                    ),
                  ),
                if (widget.showAllImports)
                  Positioned.fill(
                    child: _whileResting(
                      CustomPaint(
                        painter: ArchitectureEdgePainter.all(
                          layout: layout,
                          theme: theme,
                        ),
                      ),
                    ),
                  ),
                if (layout.orientation == ArchitectureOrientation.folders)
                  Positioned.fill(
                    child: _whileResting(
                      CustomPaint(
                        painter: ArchitectureEdgePainter.folders(
                          layout: layout,
                          theme: theme,
                        ),
                      ),
                    ),
                  ),
                if (layout.folderLinks.isNotEmpty)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ValueListenableBuilder(
                        valueListenable: _hoveredFolder,
                        builder: (_ /*context*/, folder, _ /*child*/) =>
                            folder == null
                            ? const SizedBox.shrink()
                            : RepaintBoundary(
                                child: CustomPaint(
                                  painter: ArchitectureEdgePainter.folder(
                                    layout: layout,
                                    folder: folder,
                                    theme: theme,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                for (final caption in layout.captions)
                  Positioned.fromRect(
                    rect: caption.rect,
                    child: _caption(context, caption),
                  ),
                Positioned.fill(
                  child: ValueListenableBuilder(
                    valueListenable: widget.hovered,
                    builder: (_ /*context*/, hovered, _ /*child*/) =>
                        _focused(theme, hovered),
                  ),
                ),
                // Last, so the painted imports above the boxes don't take
                // their taps
                for (final folder in layout.folders)
                  Positioned.fromRect(
                    rect: folder.header,
                    child: MouseRegion(
                      onEnter: (_) => _hoveredFolder.value = folder.path,
                      onExit: (_) {
                        if (_hoveredFolder.value == folder.path) {
                          _hoveredFolder.value = null;
                        }
                      },
                      child: TreeRow(
                        icon: ExpansionChevron(isExpanded: folder.isExpanded),
                        name: folder.label,
                        nameStyle: AppTextStyle.captionStrong,
                        trailing: [
                          Text(
                            folder.detail,
                            style: AppTextStyle.secondary(context),
                          ),
                        ],
                        onTap: () => widget.onToggleFolder?.call(folder.path),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A layer's name and file count, or a folder's path, at the bottom of
  /// its box.
  Widget _caption(BuildContext context, ArchitectureCaption caption) {
    final detail = caption.detail;
    return Align(
      alignment: Alignment.bottomLeft,
      child: Text.rich(
        TextSpan(
          text: caption.text,
          children: [
            if (detail != null)
              TextSpan(
                text: '  $detail',
                style: AppTextStyle.secondary(context),
              ),
          ],
        ),
        style: caption.isLayer
            ? AppTextStyle.title
            : AppTextStyle.captionStrong,
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
      ),
    );
  }

  /// The focused file's imports and every file's box, highlighted around
  /// [hovered], else the selected file.
  Widget _focused(ThemeData theme, String? hovered) {
    final layout = widget.layout;
    final selected = widget.selected;
    // A file gone after a re-analysis is no longer hovered
    final pointed = layout.nodes.containsKey(hovered) ? hovered : null;
    final focus = widget.filter.focusing(pointed ?? selected);
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: ArchitectureEdgePainter.focused(
                layout: layout,
                focus: focus,
                theme: theme,
              ),
            ),
          ),
        ),
        for (final MapEntry(key: file, value: rect) in layout.nodes.entries)
          Positioned.fromRect(rect: rect, child: _node(file, focus)),
      ],
    );
  }

  /// The box of [file] around [focus], the one built before while it
  /// looks the same.
  Widget _node(String file, ArchitectureFocus focus) {
    final look = (
      role: focus.roleOf(file),
      isSelected: file == widget.selected,
      isMatch: focus.isMatch(file),
    );
    if (_nodes[file] case (final built, final node) when built == look) {
      return node;
    }
    final node = ArchitectureNode(
      path: file,
      rootPath: widget.layout.graph.rootPath,
      role: look.role,
      isSelected: look.isSelected,
      isMatch: look.isMatch,
      issues: widget.layout.graph.issues[file] ?? const [],
      // Through the current widget: a box is kept across rebuilds
      onHover: (isInside) => widget.onHover(file, isInside),
      onSelect: () => widget.onSelect(file),
      onOpen: () => widget.onOpen(file),
    );
    _nodes[file] = (look, node);
    return node;
  }

  /// [layer], the resting edges, shown while no file or folder is
  /// hovered, so the hovered one's edges read alone; hidden, it keeps its
  /// painted layer for when it shows again.
  Widget _whileResting(Widget layer) => ListenableBuilder(
    listenable: Listenable.merge([widget.hovered, _hoveredFolder]),
    builder: (_ /*context*/, child) => Visibility.maintain(
      visible: widget.hovered.value == null && _hoveredFolder.value == null,
      child: child!,
    ),
    child: RepaintBoundary(child: layer),
  );
}
