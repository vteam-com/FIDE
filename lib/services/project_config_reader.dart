import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dart_package_config.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/l10n_config.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pubspec.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

/// Reads how a project is set up from its files: its `pubspec.yaml`, its
/// `l10n.yaml` and its platform folders, leaving the parsing to the models.
class ProjectConfigReader {
  /// Creates a reader of the files on disk.
  const ProjectConfigReader();

  static final Logger _logger = Logger('ProjectConfigReader');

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
  static String? packageNameIn(String projectPath) =>
      pubspecIn(projectPath)?.name;

  /// The pubspec.yaml in [folder], a project's or a package's, read at
  /// once, as analyses running in an isolate do; null when it is missing.
  static Pubspec? pubspecIn(String folder) {
    final yaml = readIfExistsSync(p.join(folder, Pubspec.fileName));
    return yaml == null ? null : Pubspec.parse(yaml);
  }

  /// The `pubspec_overrides.yaml` of the project at [projectPath], read at
  /// once; null when it has none.
  static Pubspec? pubspecOverridesIn(String projectPath) {
    final yaml = readIfExistsSync(ProjectPaths(projectPath).pubspecOverrides);
    return yaml == null ? null : Pubspec.parse(yaml);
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
      (throw Exception(AppStrings.pubspecYamlHasNoName));

  /// Rewrites the pubspec of the project at [projectPath] with what
  /// [change] makes of its text, when that differs; false when the
  /// project has none.
  Future<bool> updatePubspec(
    String projectPath,
    String Function(String yaml) change,
  ) => updateFile(ProjectPaths(projectPath).pubspec, change);

  /// Rewrites the file at [path] with what [change] makes of its text,
  /// when that differs; false when there is no such file.
  Future<bool> updateFile(
    String path,
    String Function(String text) change,
  ) async {
    final text = await readIfExists(path);
    if (text == null) return false;
    final changed = change(text);
    if (changed != text) await File(path).writeAsString(changed);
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

  /// The text of the file at [path], read at once; null when it can't be
  /// read, such as a file removed since it was listed, logging why.
  static String? readOrNullSync(String path) {
    try {
      return File(path).readAsStringSync();
    } on FileSystemException catch (error) {
      _logger.fine('Could not read $path: $error');
      return null;
    }
  }

  /// The packages the project at [projectPath] resolves, from the package
  /// config `pub get` wrote, read at once, as analyses running in an
  /// isolate do; null before `pub get` wrote it.
  static DartPackageConfig? packageConfigIn(String projectPath) {
    final configPath = p.join(projectPath, DartPackageConfig.file);
    final json = readIfExistsSync(configPath);
    return json == null
        ? null
        : DartPackageConfig.parse(json, configPath: configPath);
  }
}
