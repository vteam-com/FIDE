import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/project_config_reader.dart';

/// Reads the identifier each platform's app is known by to the stores and
/// the system, such as `com.example.shop`, from its native project.
class AppIdentifierReader {
  /// Creates a reader of the native projects' files through [_config].
  const AppIdentifierReader(this._config);

  /// An Android `applicationId`, in a Gradle file in Groovy or Kotlin.
  static final RegExp _applicationId = RegExp(
    r'''\bapplicationId\s*=?\s*["']([^"']+)["']''',
  );

  /// The bundle identifier of an Xcode target, in its project or an
  /// `.xcconfig` file; not one made of variables, nor the tests' own.
  static final RegExp _bundleId = RegExp(
    r'\bPRODUCT_BUNDLE_IDENTIFIER\s*=\s*"?([\w.-]+)\b(?<!\.RunnerTests)'
    r'"?\s*(?:;|$)',
    multiLine: true,
  );

  /// A GTK app's identifier, in its CMake file.
  static final RegExp _gtkId = RegExp(r'\bAPPLICATION_ID\s+"([^"]+)"');

  /// The files holding each platform's identifier, from its folder, the
  /// first found being read, with what matches it there; the web and
  /// Windows have none.
  static final Map<FlutterPlatform, (List<String>, RegExp)> _places = {
    FlutterPlatform.android: (
      ['app/build.gradle.kts', 'app/build.gradle'],
      _applicationId,
    ),
    FlutterPlatform.ios: (['Runner.xcodeproj/project.pbxproj'], _bundleId),
    FlutterPlatform.macos: (['Runner/Configs/AppInfo.xcconfig'], _bundleId),
    FlutterPlatform.linux: (['CMakeLists.txt'], _gtkId),
  };

  final ProjectConfigReader _config;

  /// The identifier of the app of the project at [projectPath] on
  /// [platform]; null when the platform has none, or none is written there.
  Future<String?> identifierOf(
    String projectPath,
    FlutterPlatform platform,
  ) async {
    final (files, pattern) = _places[platform] ?? (const [], _gtkId);
    final paths = ProjectPaths(projectPath);
    for (final file in files) {
      final text = await _config.readIfExists(
        paths.absoluteOf('${platform.name}/$file'),
      );
      if (text != null) return pattern.firstMatch(text)?.group(1);
    }
    return null;
  }

  /// The organization of the project at [projectPath], what its apps'
  /// identifiers start with (`com.example`), for a new app on [platform]:
  /// the one of its other Apple app first when [platform] is Apple's, as
  /// both are often the same app in the store; null when no app tells it.
  Future<String?> organizationFor(
    String projectPath,
    FlutterPlatform platform,
  ) async {
    final others = [
      for (final other in FlutterPlatform.values)
        if (other.isApple == platform.isApple) other,
      for (final other in FlutterPlatform.values)
        if (other.isApple != platform.isApple) other,
    ];
    for (final other in others) {
      final identifier = await identifierOf(projectPath, other);
      final end = identifier?.lastIndexOf('.') ?? 0;
      if (identifier != null && end > 0) return identifier.substring(0, end);
    }
    return null;
  }
}
