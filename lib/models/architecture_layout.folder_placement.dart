part of 'architecture_layout.dart';

/// Places fCheck's folder layers of [graph] for [ArchitectureLayout]: each
/// folder a box nested in its parent's, as fCheck orders them, its header
/// row, then, when [expanded], its files and its sub folders' boxes; the
/// folder dependencies in lanes on the left, between the headers of the
/// folders shown, and the imports in lanes on the right, between the files
/// shown, each lane given by [ArchitectureLanes].
class _FolderPlacement {
  _FolderPlacement(this.graph, this.expanded);

  /// The folders shown expanded, by path in fCheck's folder layers.
  final Set<String> expanded;

  /// The boxes of the folders shown, parents before their sub folders.
  final List<ArchitectureFolderBox> folders = [];

  /// The files laid out.
  final ArchitectureGraph graph;

  /// The header of each folder shown, by path.
  final Map<String, Rect> headers = {};

  /// The box of each file shown.
  final Map<String, Rect> nodes = {};

  /// The dependencies between the folders shown, with their headers.
  late final List<
    ({fcheck.FolderLayersDependency dependency, Rect from, Rect to})
  >
  _dependencies = [
    for (final dependency in graph.folderLayers.dependencies)
      if ((headers[dependency.source], headers[dependency.target]) case (
        final from?,
        final to?,
      ))
        (dependency: dependency, from: from, to: to),
  ];

  /// The lane of each of [_dependencies], 0 the closest to the boxes.
  late final List<int> _dependencyLanes = ArchitectureLanes.assign([
    for (final link in _dependencies) (link.from.center.dy, link.to.center.dy),
  ]);

  /// The imports between files shown, with their boxes.
  late final List<({String source, String target, Rect from, Rect to})>
  _imports = [
    for (final MapEntry(key: source, value: targets) in graph.callees.entries)
      if (nodes[source] case final from?)
        for (final target in targets)
          if (nodes[target] case final to?)
            (source: source, target: target, from: from, to: to),
  ];

  /// The lane of each of [_imports], 0 the closest to the boxes.
  late final List<int> _importLanes = ArchitectureLanes.assign([
    for (final import in _imports) (import.from.center.dy, import.to.center.dy),
  ]);

  /// Where each shown file's imports and importers end while it is in
  /// focus, whether it imports them: at the other file's box, or at the
  /// header of the closed folder hiding it, one end per folder and
  /// direction.
  late final Map<String, List<({bool isImport, Offset end})>> _focusedEnds = {
    for (final file in nodes.keys) file: _focusedEndsOf(file),
  };

  /// The lane of each of [_focusedEnds]' ends, by file, 0 the closest to
  /// the boxes: every edge in a lane of its own, as no other edge shows
  /// meanwhile.
  late final Map<String, List<int>> _focusedLanes = {
    for (final MapEntry(key: file, value: ends) in _focusedEnds.entries)
      file: ArchitectureLanes.assign([
        for (final (isImport: _, :end) in ends)
          (nodes[file]!.center.dy, end.dy),
      ]),
  };

  /// How many lanes the imports of the file in focus take on the right,
  /// at most.
  int get focusedLaneCount => _focusedLanes.values.fold(
    0,
    (most, lanes) => math.max(most, ArchitectureLanes.countOf(lanes)),
  );

  /// How many lanes the folder dependencies take on the left.
  int get dependencyLaneCount => ArchitectureLanes.countOf(_dependencyLanes);

  /// How many lanes the imports take on the right.
  int get importLaneCount => ArchitectureLanes.countOf(_importLanes);

  /// The x of each import's lane, by importing then imported file, its
  /// lanes on the right of [right], the boxes' right edge.
  Map<String, Map<String, double>> importLanesRightOf(double right) {
    final lanes = <String, Map<String, double>>{};
    for (final (index, (:source, :target, from: _, to: _))
        in _imports.indexed) {
      (lanes[source] ??= {})[target] =
          right + ArchitectureLayout.laneOffset(_importLanes[index]);
    }
    return lanes;
  }

  /// The edges of each file shown while it is in focus, their lanes on the
  /// right of [right], the boxes' right edge, as far apart as
  /// [ArchitectureLayout.focusedLaneGap].
  Map<String, List<ArchitectureFocusedLink>> focusedLinksRightOf(
    double right,
  ) => {
    for (final MapEntry(key: file, value: ends) in _focusedEnds.entries)
      file: [
        for (final (index, (:isImport, :end)) in ends.indexed)
          (
            isImport: isImport,
            end: end,
            lane:
                right +
                ArchitectureLayout.laneOffset(
                  _focusedLanes[file]![index],
                  gap: ArchitectureLayout.focusedLaneGap,
                ),
          ),
      ],
  };

  /// The ends of [file]'s edges in focus, for [_focusedEnds].
  List<({bool isImport, Offset end})> _focusedEndsOf(String file) {
    // By a key telling files and folders apart, so the files of one
    // closed folder make one edge
    final ends = <(bool, String), Offset>{};
    void reach(String other, bool isImport) {
      if (nodes[other] case final node?) {
        ends[(isImport, other)] = node.centerRight;
        return;
      }
      for (final folder in (graph.foldersHolding[other] ?? const []).reversed) {
        if (headers[folder] case final header?) {
          ends[(isImport, '$_folderKey$folder')] = header.centerRight;
          return;
        }
      }
    }

    for (final callee in graph.callees[file] ?? const <String>[]) {
      reach(callee, true);
    }
    for (final caller in graph.callers[file] ?? const <String>[]) {
      reach(caller, false);
    }
    return [
      for (final MapEntry(key: (isImport, _), value: end) in ends.entries)
        (isImport: isImport, end: end),
    ];
  }

  /// What starts the key of an edge's end that is a folder, unlike any
  /// file path.
  static const String _folderKey = 'folder:';

  /// The dependencies between the folders shown, each drawn between their
  /// headers in its lane on the left of [left], the boxes' left edge.
  List<ArchitectureFolderLink> linksLeftOf(double left) => [
    for (final (index, (:dependency, :from, :to)) in _dependencies.indexed)
      ArchitectureFolderLink(
        source: dependency.source,
        target: dependency.target,
        from: from,
        to: to,
        lane: left - ArchitectureLayout.laneOffset(_dependencyLanes[index]),
        isUpward:
            dependency.isUpward ||
            dependency.imports.any((import) => import.isUpward),
        isInCycle: dependency.isInCycle,
      ),
  ];

  /// The width [folder]'s box takes, expanded or not, so boxes keep their
  /// width as folders open: its files', or its widest sub folder's inset
  /// in it.
  static double widthOf(fcheck.FolderLayersFolder folder) {
    const padding = ArchitectureLayout.folderPadding;
    var width = ArchitectureLayout.nodeWidth + padding + padding;
    for (final child in folder.children) {
      width = math.max(
        width,
        ArchitectureLayout.folderIndent + widthOf(child) + padding,
      );
    }
    return width;
  }

  /// Places [folder]'s box at [origin], [width] wide, filled by its
  /// header and, when expanded, its files and its sub folders' boxes
  /// inset under them; returns the box's height.
  double place(fcheck.FolderLayersFolder folder, Offset origin, double width) {
    const padding = ArchitectureLayout.folderPadding;
    const rowHeight = ArchitectureLayout.nodeHeight;
    final isExpanded = expanded.contains(folder.path);
    final left = origin.dx + padding;
    final innerWidth = width - padding - padding;
    final header = Rect.fromLTWH(
      left,
      origin.dy + padding,
      innerWidth,
      rowHeight,
    );
    headers[folder.path] = header;
    // Added before its sub folders, so it is drawn under them
    final index = folders.length;
    folders.add(_box(folder, origin & Size.zero, header, isExpanded));
    var top = header.bottom;
    if (isExpanded) {
      for (final file in folder.files) {
        if (!graph.layers.containsKey(file)) continue;
        top += ArchitectureLayout.nodeGap;
        nodes[file] = Rect.fromLTWH(
          left,
          top,
          ArchitectureLayout.nodeWidth,
          rowHeight,
        );
        top += rowHeight;
      }
      for (final child in folder.children) {
        top += ArchitectureLayout.nodeGap;
        top += place(
          child,
          Offset(left + ArchitectureLayout.folderIndent, top),
          innerWidth - ArchitectureLayout.folderIndent,
        );
      }
    }
    final height = top + padding - origin.dy;
    folders[index] = _box(
      folder,
      origin & Size(width, height),
      header,
      isExpanded,
    );
    return height;
  }

  /// The box of [folder] drawn in [rect], its header in [header].
  ArchitectureFolderBox _box(
    fcheck.FolderLayersFolder folder,
    Rect rect,
    Rect header,
    bool isExpanded,
  ) => ArchitectureFolderBox(
    path: folder.path,
    label: folder.isVirtual
        ? folder.name
        : ProjectPaths(graph.rootPath).relativeOf(folder.directory),
    detail: folder.files.length.count(AppStrings.fileNoun),
    rect: rect,
    header: header,
    isExpanded: isExpanded,
    isInCycle: folder.isInCycle,
  );
}
