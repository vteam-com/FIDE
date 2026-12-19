import 'dart:io';
import 'dart:isolate';

import 'package:fide/models/folder_size.dart';
import 'package:fide/models/project_disk_usage.dart';
import 'package:path/path.dart' as p;

/// Measures how much disk files and folders take, every file under a
/// folder counted, hidden ones and those a build writes included; never
/// through `ProjectFileWalker`, which leaves those out, as they are where
/// the disk goes. Walked in a background isolate, as an SDK or the pub
/// cache holds hundreds of thousands of files; links are not followed,
/// so nothing is counted twice through one.
class DiskUsageReader {
  /// Creates a reader of the disk.
  const DiskUsageReader();

  /// The folder the Dart analysis server keeps its cache in, under the
  /// user's home folder (Windows' local application data).
  static const String _analysisCacheFolder = '.dartServer';

  /// How much disk the project folder [root] takes: each top folder, the
  /// largest first, and the files directly in it; throws a
  /// [FileSystemException] when [root] can't be listed.
  Future<ProjectDiskUsage> project(String root) =>
      Isolate.run(() => _projectSync(root));

  /// The size of each of [paths] that exists, by path.
  Future<Map<String, FolderSize>> sizesOf(List<String> paths) => Isolate.run(
    () => {
      for (final path in paths)
        if (_exists(path)) path: FolderSize(path, bytesUnder(path)),
    },
  );

  /// The bytes [paths] take together, those missing counting nothing.
  Future<int> totalOf(List<String> paths) => Isolate.run(
    () => paths.fold<int>(0, (sum, path) => sum + bytesUnder(path)),
  );

  /// The folder the Dart analysis server keeps its cache in, for the user
  /// whose [environment] is given; null when the home folder is unknown.
  static String? analysisCacheOf(Map<String, String> environment) {
    final home = Platform.isWindows
        ? environment['LOCALAPPDATA']
        : environment['HOME'];
    return home == null ? null : p.join(home, _analysisCacheFolder);
  }

  /// The bytes the file at [path] takes, or every file under the folder
  /// at [path], read without waiting; a file removed or a folder that
  /// can't be listed meanwhile counts nothing.
  static int bytesUnder(String path) {
    try {
      return switch (FileSystemEntity.typeSync(path, followLinks: false)) {
        FileSystemEntityType.directory =>
          Directory(path)
              .listSync(followLinks: false)
              .fold(0, (sum, entity) => sum + bytesUnder(entity.path)),
        FileSystemEntityType.file => File(path).lengthSync(),
        _ => 0,
      };
    } on FileSystemException {
      return 0;
    }
  }

  /// [project] read without waiting, for an isolate.
  static ProjectDiskUsage _projectSync(String root) {
    final folders = <FolderSize>[];
    var filesBytes = 0;
    for (final entity in Directory(root).listSync(followLinks: false)) {
      final bytes = bytesUnder(entity.path);
      if (entity is Directory) {
        folders.add(FolderSize(entity.path, bytes));
      } else {
        filesBytes += bytes;
      }
    }
    folders.sort((a, b) => b.bytes.compareTo(a.bytes));
    return ProjectDiskUsage(
      root: root,
      folders: folders,
      filesBytes: filesBytes,
    );
  }

  /// Whether something is at [path], a link counted as itself.
  static bool _exists(String path) =>
      FileSystemEntity.typeSync(path, followLinks: false) !=
      FileSystemEntityType.notFound;
}
