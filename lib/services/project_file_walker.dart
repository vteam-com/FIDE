import 'dart:io';
import 'dart:isolate';

import 'package:fide/models/file_extension.dart';
import 'package:fide/models/project_files.dart';
import 'package:path/path.dart' as p;

/// Finds a project's [ProjectFiles] on disk: walks its folders without
/// going into the ones left out, and lists a folder's files.
///
/// Stateless and plain Dart, so analyses running in an isolate use it as
/// the services do.
class ProjectFileWalker {
  /// Creates a walker of the files on disk.
  const ProjectFileWalker();

  /// The files and folders under the folder [root], without going into
  /// the ones left out; throws when [root] can't be listed.
  Stream<FileSystemEntity> entities(String root) async* {
    await for (final entity in Directory(root).list(followLinks: false)) {
      if (ProjectFiles.isSkipped(p.basename(entity.path))) continue;
      yield entity;
      if (entity is Directory) yield* entities(entity.path);
    }
  }

  /// The files and folders under the folder [root], as [entities] finds
  /// them, read without waiting, for the analyses running synchronously
  /// in an isolate; none when [root] does not exist.
  Iterable<FileSystemEntity> entitiesSync(String root) sync* {
    final directory = Directory(root);
    if (!directory.existsSync()) return;
    for (final entity in directory.listSync(followLinks: false)) {
      if (ProjectFiles.isSkipped(p.basename(entity.path))) continue;
      yield entity;
      if (entity is Directory) yield* entitiesSync(entity.path);
    }
  }

  /// Absolute paths of the Dart files under the folder [root], as
  /// [dartFiles] finds them, read without waiting and sorted; none when
  /// [root] does not exist.
  List<String> dartFilesSync(String root) => [
    for (final entity in entitiesSync(root))
      if (entity is File &&
          ProjectFiles.isListed(entity.path, FileExtension.dart))
        p.normalize(entity.path),
  ]..sort();

  /// Paths of the files directly in the folder [folder] ending with
  /// [extension], leaving out the hidden ones; none when [folder] does not
  /// exist.
  Future<List<String>> filesIn(
    String folder, {
    required String extension,
  }) async {
    final directory = Directory(folder);
    if (!await directory.exists()) return [];
    return [
      await for (final entity in directory.list())
        if (entity is File && ProjectFiles.isListed(entity.path, extension))
          entity.path,
    ];
  }

  /// The files under the folder [root], only those ending with
  /// [extension] when given, without going into the folders left out;
  /// throws when [root] can't be listed.
  Stream<File> walk(String root, {String? extension}) => entities(root)
      .where(
        (entity) =>
            entity is File && ProjectFiles.isListed(entity.path, extension),
      )
      .cast<File>();

  /// When a file under the folder [root], as [walk] finds them, last
  /// changed; null when it holds none. Walked in a background isolate, as
  /// a project holds thousands of files to stat; throws a
  /// [FileSystemException] when a folder can't be listed.
  Future<DateTime?> lastModified(String root) =>
      Isolate.run(() => const ProjectFileWalker()._lastModifiedSync(root));

  /// [lastModified] read without waiting, for an isolate.
  DateTime? _lastModifiedSync(String root) {
    DateTime? newest;
    for (final entity in entitiesSync(root)) {
      if (entity is! File || !ProjectFiles.isListed(entity.path, null)) {
        continue;
      }
      final modified = entity.statSync().modified;
      if (newest == null || modified.isAfter(newest)) newest = modified;
    }
    return newest;
  }

  /// Absolute paths of the Dart files under the folder [root], as [walk]
  /// finds them.
  Future<List<String>> dartFiles(String root) => walk(
    root,
    extension: FileExtension.dart,
  ).map((file) => file.path).toList();
}
