part of 'architecture_layout.dart';

/// A dependency between two sibling folders of the folder layers, drawn
/// on the left of their boxes, from the depending folder's header to the
/// header of the folder it depends on.
class ArchitectureFolderLink {
  /// The header of the folder depending on the other.
  final Rect from;

  /// Whether either folder is in a folder cycle.
  final bool isInCycle;

  /// The x of the vertical line the link runs along, on the left of the
  /// folder boxes, which no other link's line overlaps.
  final double lane;

  /// Whether fCheck reports an import of the dependency pointing to a
  /// folder above its file's.
  final bool isUpward;

  /// The path of the folder depending on the other, in fCheck's folder
  /// layers.
  final String source;

  /// The path of the folder depended on, in fCheck's folder layers.
  final String target;

  /// The header of the folder depended on.
  final Rect to;

  /// Creates the link from [source]'s header [from] to [target]'s header
  /// [to].
  const ArchitectureFolderLink({
    required this.source,
    required this.target,
    required this.from,
    required this.to,
    required this.lane,
    this.isUpward = false,
    this.isInCycle = false,
  });
}
