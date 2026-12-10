import 'dart:io';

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

  /// Absolute paths of the Dart files under the folder [root], as [walk]
  /// finds them.
  Future<List<String>> dartFiles(String root) => walk(
    root,
    extension: ProjectFiles.dartExtension,
  ).map((file) => file.path).toList();
}
