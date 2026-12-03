part of 'architecture_layout.dart';

/// A folder's box in the folder layers of the architecture graph: its
/// header row, which expands and collapses it, then, while expanded, its
/// files and its sub folders' boxes.
class ArchitectureFolderBox {
  /// The number of files directly in the folder, such as "3 files".
  final String detail;

  /// Where the folder's header row is drawn, atop [rect].
  final Rect header;

  /// Whether the folder shows its files and sub folders.
  final bool isExpanded;

  /// Whether fCheck reports the folder in a folder cycle.
  final bool isInCycle;

  /// The folder's name, relative to the project, `...` for the loose
  /// files of a folder with sub folders.
  final String label;

  /// The folder's path in fCheck's folder layers, which identifies it.
  final String path;

  /// Where the box is drawn.
  final Rect rect;

  /// Creates the box of the folder at [path], drawn in [rect].
  const ArchitectureFolderBox({
    required this.path,
    required this.label,
    required this.detail,
    required this.rect,
    required this.header,
    required this.isExpanded,
    this.isInCycle = false,
  });
}
