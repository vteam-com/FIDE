import 'package:fide/models/architecture_graph.dart';
import 'package:fide/models/architecture_layout.dart';

/// Which folders of fCheck's folder layers are open, and their layout:
/// the top folder alone at first, then the folders the user opens, those
/// holding a file to show, and, for the time they are asked for, those
/// holding extra files (a filter's matches). Laid out again only when
/// what is open or the edge style changes.
class ArchitectureFolderArrangement {
  /// The folders open, by path in fCheck's folder layers; null until the
  /// first layout, which opens the top folder alone.
  Set<String>? _expanded;

  /// The folder layers last laid out, with what they were laid out for.
  ({
    ArchitectureGraph graph,
    Set<String> open,
    ArchitectureEdgeStyle style,
    ArchitectureLayout layout,
  })?
  _last;

  /// [graph] laid out in its folder layers, its edges drawn in [style],
  /// the folders open and those holding [showing] opened for now.
  ArchitectureLayout layoutOf(
    ArchitectureGraph graph,
    ArchitectureEdgeStyle style, {
    Iterable<String> showing = const [],
  }) {
    final open = {
      ..._expandedIn(graph),
      for (final file in showing) ...?graph.foldersHolding[file],
    };
    if (_last case final last?
        when last.graph == graph &&
            last.style == style &&
            last.open.length == open.length &&
            last.open.containsAll(open)) {
      return last.layout;
    }
    final layout = ArchitectureLayout(
      graph,
      orientation: ArchitectureOrientation.folders,
      expanded: open,
      edgeStyle: style,
    );
    _last = (graph: graph, open: open, style: style, layout: layout);
    return layout;
  }

  /// Opens the folders of [graph] holding [file], so its box shows.
  void openTo(ArchitectureGraph graph, String file) =>
      _expanded = {..._expandedIn(graph), ...?graph.foldersHolding[file]};

  /// Opens the folder at [path] of fCheck's folder layers, or closes it.
  void toggle(String path) {
    final expanded = {...?_expanded};
    if (!expanded.remove(path)) expanded.add(path);
    _expanded = expanded;
  }

  /// The folders open, the top folder of [graph] alone at first.
  Set<String> _expandedIn(ArchitectureGraph graph) =>
      _expanded ??= {?graph.folderLayers.root?.path};
}
