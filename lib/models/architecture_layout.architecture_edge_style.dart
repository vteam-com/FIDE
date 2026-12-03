part of 'architecture_layout.dart';

/// How the folder layers of the architecture graph draw their edges, each
/// along its own lane beside the folder boxes.
enum ArchitectureEdgeStyle {
  /// Straight across to the lane, along it and straight back, with
  /// rounded corners, as fCheck's diagrams draw them.
  elbows,

  /// One smooth bend reaching out to the lane.
  curves,
}
