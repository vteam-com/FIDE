import 'dart:math' as math;

import 'package:fide/models/architecture_focus.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:material_ui/material_ui.dart';

/// One import of the architecture graph: the importing file, the imported
/// one, and the curve drawn between them.
typedef ArchitectureEdge = ({String source, String target, Path path});

/// The curves of an [ArchitectureLayout]'s imports, built once per layout
/// and reused by every paint: each runs from the importing file to the
/// imported one along the layers' stacking (bottom to top when top down,
/// right to left when left to right), or, in the folder layers, along its
/// own lane on the right of the folder boxes, the folder dependencies along
/// theirs on the left, as fCheck's diagrams route them; only the imports
/// between files shown are drawn.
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
                  path: switch (layout.importLanes[source]?[target]) {
                    final lane? => _laned(
                      from.centerRight,
                      to.centerRight,
                      lane,
                      layout.edgeStyle,
                    ),
                    null => _edge(from, to, layout.orientation),
                  },
                ),
      ],
      folderLinks = [
        for (final link in layout.folderLinks)
          (
            link: link,
            path: _laned(
              link.from.centerLeft,
              link.to.centerLeft,
              link.lane,
              layout.edgeStyle,
            ),
          ),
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

  /// The largest share of a lane's run each of its two corners takes.
  static const double _cornerShare = 0.5;

  /// The edges [focusedOn] built, by file.
  final Map<String, List<({ArchitectureRole role, Path path})>> _focused = {};

  /// The layout the curves are drawn for.
  final ArchitectureLayout _layout;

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

  /// The dependencies of and on the folder at [folder], a path of fCheck's
  /// folder layers.
  Iterable<({ArchitectureFolderLink link, Path path})> linksTouching(
    String folder,
  ) => folderLinks.where(
    (link) => link.link.source == folder || link.link.target == folder,
  );

  /// The edges drawn while [file] is in focus, each in its role: in the
  /// file layers, its imports; in the folder layers, also those whose
  /// other file is hidden in a closed folder, rolled up to that folder's
  /// header, one per folder and role, every edge in a lane of its own
  /// beside the boxes, as no other edge shows meanwhile.
  List<({ArchitectureRole role, Path path})> focusedOn(String file) =>
      _focused[file] ??= _layout.orientation == ArchitectureOrientation.folders
      ? _focusedInFolders(file)
      : [
          for (final edge in touching(file))
            (
              role: edge.source == file
                  ? ArchitectureRole.callee
                  : ArchitectureRole.caller,
              path: edge.path,
            ),
        ];

  /// The edges of [file] in the folder layers, for [focusedOn], each
  /// from the importing end to the imported one.
  List<({ArchitectureRole role, Path path})> _focusedInFolders(String file) {
    final from = _layout.nodes[file];
    if (from == null) return const [];
    final start = from.centerRight;
    final style = _layout.edgeStyle;
    return [
      for (final (:end, :isImport, :lane)
          in _layout.focusedLinks[file] ?? const <ArchitectureFocusedLink>[])
        isImport
            ? (
                role: ArchitectureRole.callee,
                path: _laned(start, end, lane, style),
              )
            : (
                role: ArchitectureRole.caller,
                path: _laned(end, start, lane, style),
              ),
    ];
  }

  /// The imports into and out of [file].
  List<ArchitectureEdge> touching(String file) => _byFile[file] ?? const [];

  /// The curve from [from] to [to] across the layers of [orientation]:
  /// out of the bottom middle of [from] into the top middle of [to] when
  /// top down, out of its right middle into the left middle of [to] when
  /// left to right; bent at least [_bendShare] of a layer gap, so an
  /// import within one layer still loops out and back.
  static Path _edge(Rect from, Rect to, ArchitectureOrientation orientation) {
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

  /// The edge from [start] to [end] along the vertical line at [lane]: as
  /// fCheck's diagrams route theirs, straight across to the lane, down or
  /// up it, and straight back, turning with rounded corners
  /// ([ArchitectureEdgeStyle.elbows]), or one smooth bend reaching out to
  /// the lane ([ArchitectureEdgeStyle.curves]).
  static Path _laned(
    Offset start,
    Offset end,
    double lane,
    ArchitectureEdgeStyle style,
  ) {
    if (style == ArchitectureEdgeStyle.curves) {
      return Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(lane, start.dy, lane, end.dy, end.dx, end.dy);
    }
    final across = lane < start.dx ? -1.0 : 1.0;
    final down = end.dy < start.dy ? -1.0 : 1.0;
    // Corners no larger than half the run, so short edges still turn
    final radius = math.min(
      ArchitectureLayout.laneCornerRadius,
      (end.dy - start.dy).abs() * _cornerShare,
    );
    final turnX = lane - across * radius;
    return Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(turnX, start.dy)
      ..quadraticBezierTo(lane, start.dy, lane, start.dy + down * radius)
      ..lineTo(lane, end.dy - down * radius)
      ..quadraticBezierTo(lane, end.dy, turnX, end.dy)
      ..lineTo(end.dx, end.dy);
  }
}
