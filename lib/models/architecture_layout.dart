import 'dart:math' as math;
import 'dart:ui';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_graph.dart';
import 'package:fide/models/architecture_lanes.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';

part 'architecture_layout.architecture_caption.dart';
part 'architecture_layout.architecture_edge_style.dart';
part 'architecture_layout.architecture_folder_box.dart';
part 'architecture_layout.architecture_folder_link.dart';
part 'architecture_layout.folder_placement.dart';
part 'architecture_layout.architecture_orientation.dart';

/// One edge of the file in focus in the folder layers: where it ends, at
/// the other file's box or at the header of the closed folder hiding it,
/// whether the file in focus imports that end, and the x of its lane.
typedef ArchitectureFocusedLink = ({Offset end, bool isImport, double lane});

/// Where the architecture view draws each file of [graph], its layers
/// stacked one after the other in [orientation], from the entry points to
/// the files everything builds on, each headed by its layer's caption.
///
/// Inside a layer, files are grouped by folder under the folder's caption:
/// one under the other in a column ([ArchitectureOrientation.leftToRight]),
/// or side by side in blocks of at most [folderBlockRows] rows in a band
/// ([ArchitectureOrientation.topDown]).
///
/// In fCheck's folder layers ([ArchitectureOrientation.folders]), each
/// folder is a box nested in its parent's, as fCheck orders them: its
/// header row, then, when expanded, its files and its sub folders; as in
/// fCheck's folders diagram, the folder dependencies run on the left, the
/// imports on the right, each along its own vertical lane, [laneGap]
/// apart, with rounded corners.
class ArchitectureLayout {
  /// Radius of the rounded corners where an edge turns into its lane and
  /// out of it.
  static const double laneCornerRadius = AppRadius.medium;

  /// Room between two lanes side by side, for edges at rest, drawn thin.
  static const double laneGap = AppSpacing.micro;

  /// Room between two lanes side by side, for the focused file's edges,
  /// drawn thicker: room enough for a visible gap between them.
  static const double focusedLaneGap = AppSpacing.medium;

  /// Room between the boxes and the lane closest to them.
  static const double laneInset = AppSpacing.large;

  /// How far a sub folder's box is inset from its parent's on the left.
  static const double folderIndent = AppSpacing.xxLarge;

  /// Room between a folder box's outline and what it holds.
  static const double folderPadding = AppSpacing.medium;

  /// Room between two folders' blocks side by side in a band.
  static const double folderBlockGap = AppSpacing.xxLarge;

  /// Most files a folder's block stacks before starting another column.
  static const int folderBlockRows = 6;

  /// Height of a folder's caption above its files.
  static const double folderCaptionHeight = AppSize.compactControl;

  /// Room between the last file of a folder and the next folder's caption
  /// in a column.
  static const double folderGap = AppSpacing.large;

  /// Height of a layer's caption atop it.
  static const double layerCaptionHeight = AppSize.panelHeaderHeight;

  /// Room between two layers, where the imports run.
  static const double layerGap = 160;

  /// Room around the whole graph.
  static const double margin = AppSpacing.huge;

  /// Room between two files of a folder.
  static const double nodeGap = AppSpacing.tiny;

  /// Height of a file's box.
  static const double nodeHeight = AppSize.rowHeight;

  /// Width of a file's box; longer names are cut short.
  static const double nodeWidth = 240;

  /// The layer and folder captions.
  final List<ArchitectureCaption> captions;

  /// The dependencies between the folders shown; none but in the folder
  /// layers.
  final List<ArchitectureFolderLink> folderLinks;

  /// The boxes of the folders shown, parents before their sub folders;
  /// none but in the folder layers.
  final List<ArchitectureFolderBox> folders;

  /// The files laid out.
  final ArchitectureGraph graph;

  /// How the edges of the folder layers are drawn along their lanes.
  final ArchitectureEdgeStyle edgeStyle;

  /// The edges of each file shown while it is in focus, in the folder
  /// layers, the files hidden in a closed folder rolled up to its header;
  /// empty in the file layers.
  final Map<String, List<ArchitectureFocusedLink>> focusedLinks;

  /// The x of each import's lane in the folder layers, by importing then
  /// imported file; empty in the file layers.
  final Map<String, Map<String, double>> importLanes;

  /// The box of each file.
  final Map<String, Rect> nodes;

  /// Which way the layers are stacked.
  final ArchitectureOrientation orientation;

  /// The size of the whole graph, margins included.
  final Size size;

  /// Lays out [graph], its layers stacked in [orientation]; in the folder
  /// layers, the folders [expanded] open, by path in fCheck's folder
  /// layers, the edges drawn in [edgeStyle].
  factory ArchitectureLayout(
    ArchitectureGraph graph, {
    ArchitectureOrientation orientation = ArchitectureOrientation.topDown,
    Set<String> expanded = const {},
    ArchitectureEdgeStyle edgeStyle = ArchitectureEdgeStyle.elbows,
  }) {
    if (orientation == ArchitectureOrientation.folders) {
      return ArchitectureLayout._folders(graph, expanded, edgeStyle);
    }
    final isTopDown = orientation == ArchitectureOrientation.topDown;
    final captions = <ArchitectureCaption>[];
    final nodes = <String, Rect>{};
    // Where the next layer starts along the stacking, and how far across
    // the widest one reaches
    var next = margin;
    var across = 0.0;
    for (final layer in graph.layerNumbers) {
      final folders = <String, List<String>>{};
      for (final file in graph.files) {
        if (graph.layers[file] != layer) continue;
        folders.putIfAbsent(graph.folderOf(file), () => []).add(file);
      }
      final origin = isTopDown ? Offset(margin, next) : Offset(next, margin);
      final fileCount = folders.values.fold(0, (sum, f) => sum + f.length);
      captions.add(
        ArchitectureCaption(
          text: graph.isLayered
              ? QualityStrings.layerNumber(layer)
              : QualityStrings.unlayered,
          detail: fileCount.count(AppStrings.fileNoun),
          rect: origin & const Size(nodeWidth, layerCaptionHeight),
          isLayer: true,
        ),
      );
      final body = origin.translate(0, layerCaptionHeight);
      final bodySize = isTopDown
          ? _placeBand(folders, body, nodes, captions)
          : _placeColumn(folders, body, nodes, captions);
      final width = math.max(nodeWidth, bodySize.width);
      final height = layerCaptionHeight + bodySize.height;
      next += (isTopDown ? height : width) + layerGap;
      across = math.max(across, isTopDown ? width : height);
    }
    final along = graph.layerNumbers.isEmpty
        ? margin + margin
        : next - layerGap + margin;
    final acrossWithMargins = margin + across + margin;
    return ArchitectureLayout._(
      graph: graph,
      orientation: orientation,
      nodes: nodes,
      captions: captions,
      size: isTopDown
          ? Size(acrossWithMargins, along)
          : Size(along, acrossWithMargins),
    );
  }

  const ArchitectureLayout._({
    required this.graph,
    required this.orientation,
    required this.nodes,
    required this.captions,
    required this.size,
    this.folders = const [],
    this.folderLinks = const [],
    this.importLanes = const {},
    this.focusedLinks = const {},
    this.edgeStyle = ArchitectureEdgeStyle.elbows,
  });

  /// Lays out [graph] in fCheck's folder layers, the folders [expanded]
  /// open: the top folder's box holding every other, the folder
  /// dependencies' lanes on its left, the imports' on its right.
  factory ArchitectureLayout._folders(
    ArchitectureGraph graph,
    Set<String> expanded,
    ArchitectureEdgeStyle edgeStyle,
  ) {
    final root = graph.folderLayers.root;
    if (root == null) {
      return ArchitectureLayout._(
        graph: graph,
        orientation: ArchitectureOrientation.folders,
        nodes: const {},
        captions: const [],
        size: const Size(margin + margin, margin + margin),
      );
    }
    final width = _FolderPlacement.widthOf(root);
    // The lanes depend on the rows alone: a first placement tells how much
    // room they take on the left, where the boxes then start
    final linkRoom = _laneRoom(
      (_FolderPlacement(
        graph,
        expanded,
      )..place(root, const Offset(margin, margin), width)).dependencyLaneCount,
    );
    final placement = _FolderPlacement(graph, expanded);
    final left = margin + linkRoom;
    final height = placement.place(root, Offset(left, margin), width);
    return ArchitectureLayout._(
      graph: graph,
      orientation: ArchitectureOrientation.folders,
      nodes: placement.nodes,
      captions: const [],
      folders: placement.folders,
      folderLinks: placement.linksLeftOf(left),
      edgeStyle: edgeStyle,
      importLanes: placement.importLanesRightOf(left + width),
      focusedLinks: placement.focusedLinksRightOf(left + width),
      // Room for the lanes of every import, or of the file in focus,
      // farther apart
      size: Size(
        left +
            width +
            math.max(
              _laneRoom(placement.importLaneCount),
              _laneRoom(placement.focusedLaneCount, gap: focusedLaneGap),
            ) +
            margin,
        margin + height + margin,
      ),
    );
  }

  /// How far from the boxes' edge the line of [lane] runs, 0 the closest,
  /// lanes [gap] apart.
  static double laneOffset(int lane, {double gap = laneGap}) =>
      laneInset + lane * gap;

  /// The room [laneCount] lanes, [gap] apart, take beside the boxes.
  static double _laneRoom(int laneCount, {double gap = laneGap}) =>
      laneCount == 0 ? 0 : laneOffset(laneCount - 1, gap: gap);

  /// Places one layer's [folders] side by side from [origin], each its
  /// caption over its files in columns of at most [folderBlockRows];
  /// returns the size they take.
  static Size _placeBand(
    Map<String, List<String>> folders,
    Offset origin,
    Map<String, Rect> nodes,
    List<ArchitectureCaption> captions,
  ) {
    var left = origin.dx;
    var height = 0.0;
    for (final (index, MapEntry(key: folder, value: files))
        in folders.entries.indexed) {
      if (index > 0) left += folderBlockGap;
      final columns = (files.length / folderBlockRows).ceil();
      final width = columns * (nodeWidth + nodeGap) - nodeGap;
      captions.add(
        ArchitectureCaption(
          text: folder,
          rect: Rect.fromLTWH(left, origin.dy, width, folderCaptionHeight),
        ),
      );
      for (final (row, file) in files.indexed) {
        nodes[file] = Rect.fromLTWH(
          left + row ~/ folderBlockRows * (nodeWidth + nodeGap),
          origin.dy +
              folderCaptionHeight +
              row % folderBlockRows * (nodeHeight + nodeGap),
          nodeWidth,
          nodeHeight,
        );
      }
      final rows = math.min(files.length, folderBlockRows);
      height = math.max(
        height,
        folderCaptionHeight + rows * (nodeHeight + nodeGap) - nodeGap,
      );
      left += width;
    }
    return Size(left - origin.dx, height);
  }

  /// Places one layer's [folders] one under the other from [origin], each
  /// its caption over its files; returns the size they take.
  static Size _placeColumn(
    Map<String, List<String>> folders,
    Offset origin,
    Map<String, Rect> nodes,
    List<ArchitectureCaption> captions,
  ) {
    var top = origin.dy;
    for (final (index, MapEntry(key: folder, value: files))
        in folders.entries.indexed) {
      if (index > 0) top += folderGap;
      captions.add(
        ArchitectureCaption(
          text: folder,
          rect: Rect.fromLTWH(origin.dx, top, nodeWidth, folderCaptionHeight),
        ),
      );
      top += folderCaptionHeight;
      for (final file in files) {
        nodes[file] = Rect.fromLTWH(origin.dx, top, nodeWidth, nodeHeight);
        top += nodeHeight + nodeGap;
      }
    }
    return Size(nodeWidth, top - nodeGap - origin.dy);
  }
}
