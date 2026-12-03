import 'dart:math' as math;

import 'package:fide/models/architecture_layout.dart';
import 'package:material_ui/material_ui.dart';

/// One import of the architecture graph: the importing file, the imported
/// one, and the curve drawn between them.
typedef ArchitectureEdge = ({String source, String target, Path path});

/// The curves of an [ArchitectureLayout]'s imports, built once per layout
/// and reused by every paint: each runs from the importing file to the
/// imported one along the layers' stacking (bottom to top when top down,
/// right to left when left to right), or loops on the right of the folder
/// boxes in the folder layers, where the folder dependencies loop on the
/// left; only the imports between files shown are drawn.
class ArchitectureEdgePaths {
  /// Builds the curves of every import of [layout].
  ArchitectureEdgePaths._(ArchitectureLayout layout)
    : _layout = layout,
      all = [
        for (final MapEntry(key: source, value: targets)
            in layout.graph.callees.entries)
          if (layout.nodes[source] case final from?)
            for (final target in targets)
              if (layout.nodes[target] case final to?)
                (
                  source: source,
                  target: target,
                  path: _edge(from, to, layout.orientation),
                ),
      ],
      folderLinks = [
        for (final link in layout.folderLinks) (link: link, path: _link(link)),
      ];

  /// The curves of [layout]'s imports, built the first time they are
  /// asked for and kept as long as [layout] is.
  factory ArchitectureEdgePaths.of(ArchitectureLayout layout) =>
      _byLayout[layout] ??= ArchitectureEdgePaths._(layout);

  /// Every import between files shown, in the graph's order.
  final List<ArchitectureEdge> all;

  /// The curve of each dependency between the folders shown, looping on
  /// the left of their boxes.
  final List<({ArchitectureFolderLink link, Path path})> folderLinks;

  /// The imports fCheck reports pointing to a folder above their file's.
  late final List<ArchitectureEdge> upward = [
    for (final edge in all)
      if (_layout.graph.isUpward(edge.source, edge.target)) edge,
  ];

  /// The layout the curves are drawn for.
  final ArchitectureLayout _layout;

  /// Share of the vertical span between two files that a loop on the
  /// right of the folder boxes reaches out, so longer imports loop wider
  /// and stay apart.
  static const double _loopShare = 0.25;

  /// Share of the span between two files, or of a layer gap when shorter,
  /// that a curve runs straight out before bending toward its end.
  static const double _bendShare = 0.5;

  /// The curves already built, by layout.
  static final Expando<ArchitectureEdgePaths> _byLayout = Expando();

  /// The imports into and out of each file, indexed on first use.
  late final Map<String, List<ArchitectureEdge>> _byFile = () {
    final byFile = <String, List<ArchitectureEdge>>{};
    for (final edge in all) {
      (byFile[edge.source] ??= []).add(edge);
      if (edge.target != edge.source) (byFile[edge.target] ??= []).add(edge);
    }
    return byFile;
  }();

  /// The imports into and out of [file].
  List<ArchitectureEdge> touching(String file) => _byFile[file] ?? const [];

  /// The curve from [from] to [to] across the layers of [orientation]:
  /// out of the bottom middle of [from] into the top middle of [to] when
  /// top down, out of its right middle into the left middle of [to] when
  /// left to right; bent at least [_bendShare] of a layer gap, so an
  /// import within one layer still loops out and back.
  static Path _edge(Rect from, Rect to, ArchitectureOrientation orientation) {
    if (orientation == ArchitectureOrientation.folders) return _loop(from, to);
    final isTopDown = orientation == ArchitectureOrientation.topDown;
    final start = isTopDown ? from.bottomCenter : from.centerRight;
    final end = isTopDown ? to.topCenter : to.centerLeft;
    final span = isTopDown ? end.dy - start.dy : end.dx - start.dx;
    final bend = math.max(span.abs(), ArchitectureLayout.layerGap) * _bendShare;
    final out = isTopDown ? Offset(0, bend) : Offset(bend, 0);
    final startControl = start + out;
    final endControl = end - out;
    return Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        startControl.dx,
        startControl.dy,
        endControl.dx,
        endControl.dy,
        end.dx,
        end.dy,
      );
  }

  /// The loop of [link] from the left middle of its depending folder's
  /// header to the left middle of the header it depends on, reaching left
  /// [_loopShare] of their vertical span, within the layout's room for
  /// folder dependencies.
  static Path _link(ArchitectureFolderLink link) {
    final start = link.from.centerLeft;
    final end = link.to.centerLeft;
    final reach = math.min(
      math.max(
        ArchitectureLayout.nodeGap,
        (end.dy - start.dy).abs() * _loopShare,
      ),
      ArchitectureLayout.folderLinksWidth,
    );
    final left = math.min(start.dx, end.dx) - reach;
    return Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(left, start.dy, left, end.dy, end.dx, end.dy);
  }

  /// The loop from the right middle of [from] to the right middle of [to],
  /// reaching right [_loopShare] of their vertical span, within the
  /// layout's room for imports.
  static Path _loop(Rect from, Rect to) {
    final start = from.centerRight;
    final end = to.centerRight;
    final reach = math.min(
      math.max(
        ArchitectureLayout.nodeGap,
        (end.dy - start.dy).abs() * _loopShare,
      ),
      ArchitectureLayout.folderImportsWidth,
    );
    final right = math.max(start.dx, end.dx) + reach;
    return Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(right, start.dy, right, end.dy, end.dx, end.dy);
  }
}
