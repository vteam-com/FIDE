import 'package:fide/models/git_file_status.dart';
import 'package:fide/models/project_node.dart';
import 'package:path/path.dart' as p;

export 'package:fide/models/git_file_status.dart';

/// A file or directory shown and selected in the explorer panels.
///
/// Plain data built from values: the tree reader stats the disk, and
/// [FileSystemItem.fromNode] copies what it read.
class FileSystemItem {
  /// The entry's name, without its directory.
  final String name;

  /// The entry's full path.
  final String path;

  /// Whether the entry is a file or a directory.
  final ProjectNodeType type;

  /// When the entry was last modified; null when not read.
  final DateTime? modified;

  /// The file's size in bytes; null for directories and when not read.
  final int? size;

  /// The entry's state in Git.
  final GitFileStatus gitStatus;

  /// Where the file moved from, as an absolute path, when Git has it
  /// renamed; null otherwise.
  final String? movedFrom;

  /// Creates an item from its values.
  const FileSystemItem({
    required this.name,
    required this.path,
    required this.type,
    this.modified,
    this.size,
    this.gitStatus = GitFileStatus.clean,
    this.movedFrom,
  });

  /// An item from [filePath] alone, without reading the disk: no date or
  /// size; a file unless [isDirectory].
  factory FileSystemItem.fromPath(
    String filePath, {
    bool isDirectory = false,
    GitFileStatus gitStatus = GitFileStatus.clean,
    String? movedFrom,
  }) {
    return FileSystemItem(
      name: p.basename(filePath),
      path: filePath,
      type: isDirectory ? ProjectNodeType.directory : ProjectNodeType.file,
      gitStatus: gitStatus,
      movedFrom: movedFrom,
    );
  }

  /// The item for a project-tree [node]: its type, date and size, with
  /// [gitStatus], which the tree doesn't hold.
  factory FileSystemItem.fromNode(
    ProjectNode node, {
    GitFileStatus gitStatus = GitFileStatus.clean,
  }) {
    return FileSystemItem(
      name: node.name,
      path: node.path,
      type: node.type,
      modified: node.modified,
      size: node.size,
      gitStatus: gitStatus,
    );
  }

  /// This item with [status] as its Git status.
  FileSystemItem withGitStatus(GitFileStatus status) {
    if (status == gitStatus) return this;
    return FileSystemItem(
      name: name,
      path: path,
      type: type,
      modified: modified,
      size: size,
      gitStatus: status,
      movedFrom: movedFrom,
    );
  }

  /// Whether this item is a directory.
  bool get isDirectory => type == ProjectNodeType.directory;

  /// Whether this item is hidden, its name starting with a dot.
  bool get isHidden => ProjectNode.isHiddenName(name);
}
