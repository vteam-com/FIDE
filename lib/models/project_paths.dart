import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/flutter_metadata.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/generated_files.dart';
import 'package:fide/models/pubspec.dart';
import 'package:path/path.dart' as p;

/// Well-known file and folder locations inside a Flutter project.
class ProjectPaths {
  /// The project's root directory.
  final String root;

  /// Creates the locations for the project at [root].
  const ProjectPaths(this.root);

  /// Name of the analyzer's options file, at the project's root.
  static const String analysisOptionsFile = 'analysis_options.yaml';

  /// Name of the build output folder.
  static const String buildFolder = 'build';

  /// Name of the folder the Dart and Flutter tools keep their state in,
  /// such as the package config.
  static const String dartToolFolder = '.dart_tool';

  /// Name of a package's commands folder.
  static const String binFolder = 'bin';

  /// Name of a package's development scripts folder.
  static const String toolFolder = 'tool';

  /// The whole project, as a path relative to its root.
  static const String wholeProject = '.';

  /// Name of the source folder.
  static const String libFolder = 'lib';

  /// The folders of a Flutter project holding its Dart code: the app's,
  /// its unit and widget tests, and its integration tests.
  static const List<String> sourceFolders = [
    libFolder,
    testFolder,
    integrationTestFolder,
  ];

  /// Name of the tests folder.
  static const String testFolder = 'test';

  /// Name of the integration tests folder.
  static const String integrationTestFolder = 'integration_test';

  /// The folders holding a project's tests.
  static const List<String> testFolders = [testFolder, integrationTestFolder];

  /// Whether [relativePath], a path in the project with `/` separators
  /// as [relativeOf] gives, is in its tests.
  static bool isTestPath(String relativePath) =>
      testFolders.any((folder) => relativePath.startsWith('$folder/'));

  /// [path] relative to [root], with `/` separators on every platform, as
  /// fCheck and the import graph name the project's files.
  String relativeOf(String path) =>
      p.posix.joinAll(p.split(p.relative(path, from: root)));

  /// Where [path] is once the file or folder at [from] is renamed to [to]:
  /// [to] for [from] itself, the same place under [to] for a path within
  /// [from]; null for any other path, which the rename leaves as it is.
  static String? renamed(
    String path, {
    required String from,
    required String to,
  }) => path == from
      ? to
      : p.isWithin(from, path)
      ? p.join(to, p.relative(path, from: from))
      : null;

  /// The absolute path of [relative], a path relative to [root] with `/`
  /// separators, as [relativeOf] gives.
  String absoluteOf(String relative) =>
      p.joinAll([root, ...p.posix.split(relative)]);

  /// The folder in `.dart_tool` FIDE keeps its own files about the project
  /// in, out of the user's sight and of version control.
  String get fideDir => p.join(root, dartToolFolder, 'fide');

  /// The `build/` output directory.
  String get buildDir => p.join(root, buildFolder);

  /// Line coverage report written by `flutter test --coverage`.
  String get coverageLcov =>
      p.join(root, GeneratedFiles.coverageFolder, GeneratedFiles.lcovName);

  /// Throws when [executable], the running app's, was built into
  /// [buildDir]: cleaning would delete the running app's own assets.
  void ensureCleanable(String executable) {
    if (p.isWithin(buildDir, executable)) {
      throw RunStrings.thisProjectIsTheRunning;
    }
  }

  /// The test mirroring the file at [path] of `lib`, such as
  /// `test/widgets/card_test.dart` for `lib/widgets/card.dart`.
  String mirrorTestOf(String path) => p.join(
    root,
    testFolder,
    '${p.withoutExtension(p.relative(path, from: libDir))}$testSuffix',
  );

  /// What a test file's name ends with.
  static const String testSuffix = '_test.dart';

  /// The file beside the test file at [testPath], named as it is but
  /// ending with [suffix] instead of [testSuffix].
  static String besideTest(String testPath, String suffix) =>
      '${testPath.substring(0, testPath.length - testSuffix.length)}$suffix';

  /// The `lib/` source directory.
  String get libDir => p.join(root, libFolder);

  /// The absolute paths of the project's [sourceFolders].
  List<String> get sourceDirs => [
    for (final folder in sourceFolders) p.join(root, folder),
  ];

  /// The folder of [platform]'s native project, such as `ios/`.
  String platformDir(FlutterPlatform platform) => p.join(root, platform.name);

  /// The app entry point.
  String get mainDart => p.join(libDir, 'main.dart');

  /// The analyzer's options file.
  String get analysisOptions => p.join(root, analysisOptionsFile);

  /// The file the Flutter tool keeps what it created of the project in.
  String get metadata => p.join(root, FlutterMetadata.fileName);

  /// The package manifest.
  String get pubspec => p.join(root, Pubspec.fileName);

  /// The resolved dependency lock file.
  String get pubspecLock => p.join(root, Pubspec.lockFileName);

  /// The project's `pubspec_overrides.yaml`, whose `dependency_overrides`
  /// pub reads in place of the pubspec's.
  String get pubspecOverrides => p.join(root, Pubspec.overridesFileName);
}
