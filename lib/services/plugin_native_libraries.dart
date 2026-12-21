import 'dart:io';

import 'package:fide/services/project_config_reader.dart';
import 'package:path/path.dart' as p;

/// Reads the third-party native libraries a Flutter plugin bundles into
/// the app, from its platform build files: the CocoaPods its podspecs
/// depend on, the Swift packages its `Package.swift` fetches, and the
/// Maven artifacts its Android Gradle file builds with; plain Dart, as
/// fCheck's analyzers are.
///
/// Such a library may be what the app needs of a plugin nothing imports:
/// `recaptcha_enterprise_flutter` brings the reCAPTCHA Enterprise SDK
/// Firebase Auth picks up natively for phone sign-in, and
/// `sqlite3_flutter_libs` the SQLite drift and sqlite3 load through
/// `dart:ffi`. A plugin bundling none (`sign_in_with_apple`, whose native
/// code only answers its own Dart API, on Apple's and Android's own
/// frameworks) does nothing for the app unless its Dart API is called.
///
/// Left out, as every plugin builds on them: Flutter's own pods and
/// packages, local Swift packages, the platforms' own libraries
/// (`androidx`, Kotlin, the Android tools), test configurations, and the
/// other Dart packages' pods and Gradle projects, plugins in their own
/// right.
class PluginNativeLibraries {
  /// Creates a stateless reader.
  const PluginNativeLibraries();

  /// The folders of a plugin holding its Apple build files.
  static const List<String> _appleFolders = ['ios', 'macos', 'darwin'];

  /// The folder of a plugin holding its Android build files.
  static const String _androidFolder = 'android';

  /// The Android Gradle files, Groovy and Kotlin.
  static const List<String> _gradleFiles = ['build.gradle', 'build.gradle.kts'];

  /// A podspec's file extension.
  static const String _podspecExtension = '.podspec';

  /// A Swift package's manifest.
  static const String _swiftManifest = 'Package.swift';

  /// The pods of Flutter's engine every Apple plugin depends on.
  static const Set<String> _flutterPods = {'Flutter', 'FlutterMacOS'};

  /// The Maven groups of the platform itself, by prefix.
  static const List<String> _platformGroups = [
    'androidx.',
    'org.jetbrains.kotlin',
    'com.android.',
    'io.flutter',
  ];

  /// A podspec dependency, `s.dependency 'Pod/Subspec', '~> 1.0'`, its
  /// pod before any subspec.
  static final RegExp _podDependency = RegExp(
    r'''\.dependency\s*\(?\s*['"]([^'"/]+)''',
  );

  /// A Swift package fetched from a URL, `.package(url: "…/name.git"`.
  static final RegExp _swiftPackage = RegExp(
    r'''\.package\s*\(\s*(?:name:\s*"[^"]*"\s*,\s*)?url:\s*"([^"]+)"''',
  );

  /// The name of a Gradle dependency's Maven group in [_gradleDependency].
  static const String _groupName = 'group';

  /// The name of a Gradle dependency's artifact in [_gradleDependency].
  static const String _artifactName = 'artifact';

  /// A Gradle dependency bundled into the app, `implementation
  /// "group:artifact:version"`, or with parentheses; `compileOnly` and the
  /// test configurations are not bundled.
  static final RegExp _gradleDependency = RegExp(
    r'''^\s*(?:implementation|api|runtimeOnly)\s*\(?\s*['"](?<group>[^'":]+):(?<artifact>[^'":]+)''',
    multiLine: true,
  );

  /// The native libraries the plugin at [root] bundles, named as their
  /// build files name them (`RecaptchaEnterprise`,
  /// `com.google.android.recaptcha:recaptcha`), in the order found;
  /// empty when it bundles none. [dartPackages] are the project's Dart
  /// packages, whose pods are plugins, not libraries.
  List<String> of(String root, {required Set<String> dartPackages}) {
    final found = <String>{};
    for (final folder in _appleFolders) {
      final apple = Directory(p.join(root, folder));
      if (!apple.existsSync()) continue;
      for (final entity in apple.listSync(recursive: true)) {
        if (entity is! File) continue;
        if (entity.path.endsWith(_podspecExtension)) {
          found.addAll(
            _matches(_podDependency, entity).where(
              (pod) =>
                  !_flutterPods.contains(pod) && !dartPackages.contains(pod),
            ),
          );
        } else if (p.basename(entity.path) == _swiftManifest) {
          found.addAll(_matches(_swiftPackage, entity).map(_swiftName));
        }
      }
    }
    for (final name in _gradleFiles) {
      final gradle = File(p.join(root, _androidFolder, name));
      if (!gradle.existsSync()) continue;
      for (final match in _gradleDependency.allMatches(_read(gradle))) {
        final group = match.namedGroup(_groupName)!;
        if (_platformGroups.any(group.startsWith)) continue;
        found.add('$group:${match.namedGroup(_artifactName)}');
      }
    }
    return found.toList();
  }

  /// The first group of each match of [pattern] in [file].
  static Iterable<String> _matches(RegExp pattern, File file) =>
      pattern.allMatches(_read(file)).map((match) => match.group(1)!);

  /// The text of [file]; empty when it can't be read.
  static String _read(File file) =>
      ProjectConfigReader.readOrNullSync(file.path) ?? '';

  /// A Swift package's name from its [url]: its last path segment,
  /// without `.git`.
  static String _swiftName(String url) =>
      p.url.basenameWithoutExtension(Uri.parse(url).path);
}
