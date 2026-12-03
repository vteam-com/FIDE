part of 'architecture_layout.dart';

/// How the architecture graph arranges the files: in fCheck's file layers,
/// stacked one way or the other, or in its folder layers.
enum ArchitectureOrientation {
  /// Layers as rows, top down like the layers of a cake: the entry points
  /// on top, the files everything builds on at the bottom.
  topDown,

  /// Layers as columns, left to right: the entry points on the left.
  leftToRight,

  /// Folders nested as in the project tree, as fCheck's folders diagram
  /// draws them: sibling folders top down by the folders they depend on,
  /// each folder's files atop its sub folders, the imports looping on the
  /// right, the upward ones flagged.
  folders,
}
