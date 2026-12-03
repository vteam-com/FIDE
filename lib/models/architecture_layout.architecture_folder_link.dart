part of 'architecture_layout.dart';

/// A dependency between two sibling folders of the folder layers, drawn
/// on the left of their boxes, from the depending folder's header to the
/// header of the folder it depends on.
class ArchitectureFolderLink {
  /// The header of the folder depending on the other.
  final Rect from;

  /// Whether either folder is in a folder cycle.
  final bool isInCycle;

  /// Whether fCheck reports an import of the dependency pointing to a
  /// folder above its file's.
  final bool isUpward;

  /// The header of the folder depended on.
  final Rect to;

  /// Creates the link from the header [from] to the header [to].
  const ArchitectureFolderLink({
    required this.from,
    required this.to,
    this.isUpward = false,
    this.isInCycle = false,
  });
}
