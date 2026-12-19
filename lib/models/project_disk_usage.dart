import 'package:fide/models/folder_size.dart';
import 'package:fide/models/project_paths.dart';
import 'package:flutter/foundation.dart';

/// How much disk a project folder takes: each of its top folders, the
/// largest first, and the files directly in it, every file counted,
/// hidden ones and those a build writes included, as they take the disk
/// too.
class ProjectDiskUsage {
  /// Creates the disk usage of the project at [root] of [folders] and
  /// [filesBytes].
  const ProjectDiskUsage({
    required this.root,
    required this.folders,
    required this.filesBytes,
  });

  /// The folders a build or `pub get` writes, which `flutter clean`
  /// deletes and the next build writes again.
  static const Set<String> regeneratedFolders = {
    ProjectPaths.buildFolder,
    ProjectPaths.dartToolFolder,
  };

  /// The project folder, as an absolute path.
  final String root;

  /// The project folder's top folders, the largest first.
  final List<FolderSize> folders;

  /// The bytes of the files directly in the project folder.
  final int filesBytes;

  /// The bytes the whole project folder takes.
  int get totalBytes =>
      folders.fold(filesBytes, (sum, folder) => sum + folder.bytes);

  @override
  bool operator ==(Object other) =>
      other is ProjectDiskUsage &&
      other.root == root &&
      other.filesBytes == filesBytes &&
      listEquals(other.folders, folders);

  @override
  int get hashCode => Object.hash(root, filesBytes, Object.hashAll(folders));
}
