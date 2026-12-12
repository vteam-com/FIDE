import 'dart:io';

import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/l10n_config.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pubspec.dart';
import 'package:path/path.dart' as p;

/// Reads how a project is set up from its files: its `pubspec.yaml`, its
/// `l10n.yaml` and its platform folders, leaving the parsing to the models.
class ProjectConfigReader {
  /// Creates a reader of the files on disk.
  const ProjectConfigReader();

  /// The `flutter gen-l10n` settings of the project at [projectPath]; the
  /// defaults when it has no `l10n.yaml`.
  Future<L10nConfig> l10nConfig(String projectPath) async {
    final content = await readIfExists(
      p.join(projectPath, L10nConfig.fileName),
    );
    return content == null ? const L10nConfig() : L10nConfig.parse(content);
  }

  /// [l10nConfig] read at once, as analyses running in an isolate do.
  static L10nConfig l10nConfigIn(String projectPath) {
    final yaml = readIfExistsSync(p.join(projectPath, L10nConfig.fileName));
    return yaml == null ? const L10nConfig() : L10nConfig.parse(yaml);
  }

  /// The package name of the project at [projectPath], read at once, as
  /// analyses running in an isolate do; null without a pubspec.
  static String? packageNameIn(String projectPath) {
    final pubspec = readIfExistsSync(ProjectPaths(projectPath).pubspec);
    return pubspec == null ? null : Pubspec.parse(pubspec).name;
  }

  /// The package name of the project at [projectPath]; null without a
  /// pubspec or a name in it.
  Future<String?> packageName(String projectPath) async =>
      (await pubspec(projectPath))?.name;

  /// The platforms that have a folder in the project at [projectPath].
  Set<FlutterPlatform> platforms(String projectPath) {
    final paths = ProjectPaths(projectPath);
    return {
      for (final platform in FlutterPlatform.values)
        if (Directory(paths.platformDir(platform)).existsSync()) platform,
    };
  }

  /// The pubspec of the project at [projectPath]; null when the project
  /// has none.
  Future<Pubspec?> pubspec(String projectPath) async {
    final content = await readIfExists(ProjectPaths(projectPath).pubspec);
    return content == null ? null : Pubspec.parse(content);
  }

  /// The package name of the project at [projectPath]; throws when it
  /// has no pubspec or no name in it, as nothing can import its files.
  Future<String> requirePackageName(String projectPath) async =>
      await packageName(projectPath) ??
      (throw Exception('pubspec.yaml has no name'));

  /// Rewrites the pubspec of the project at [projectPath] with what
  /// [change] makes of its text, when that differs; false when the
  /// project has none.
  Future<bool> updatePubspec(
    String projectPath,
    String Function(String yaml) change,
  ) async {
    final path = ProjectPaths(projectPath).pubspec;
    final yaml = await readIfExists(path);
    if (yaml == null) return false;
    final changed = change(yaml);
    if (changed != yaml) await File(path).writeAsString(changed);
    return true;
  }

  /// The text of the file at [path]; null when there is none.
  Future<String?> readIfExists(String path) async {
    final file = File(path);
    return await file.exists() ? file.readAsString() : null;
  }

  /// [readIfExists] read at once, as analyses running in an isolate do.
  static String? readIfExistsSync(String path) {
    final file = File(path);
    return file.existsSync() ? file.readAsStringSync() : null;
  }
}
