import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/json_map.dart';
import 'package:fide/models/tool_version.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:path/path.dart' as p;

part 'flutter_sdk.flutter_sdk_not_found_exception.dart';

/// Resolves the command launching the Dart tool.
typedef DartCommand = Future<String> Function();

/// Finds the root of the Dart SDK bundled with Flutter; throws a
/// [FlutterSdkNotFoundException] when Flutter isn't found.
typedef DartSdkFinder = Future<String> Function();

/// Versions of the installed Flutter SDK, read from `flutter --version`.
class FlutterSdk {
  /// The command running the Flutter tool, found on the login shell's
  /// `PATH`.
  static const String executable = ProcessRunner.flutterExecutable;

  /// The command running the Dart tool (`dart format`, `dart analyze`)
  /// found on the login shell's `PATH`, which may not be Flutter's.
  static const String dartExecutable = 'dart';

  /// The Dart tool's file name in a Dart SDK's `bin` folder on Windows.
  static const String _windowsDartFile = 'dart.exe';

  /// The folder of a Dart or Flutter SDK holding its tools.
  static const String _sdkBinFolder = 'bin';

  /// The folder of the Flutter SDK's downloads, under [_sdkBinFolder].
  static const String _cacheFolder = 'cache';

  /// Where the Flutter SDK keeps its Dart SDK, under [_sdkBinFolder].
  static const List<String> _bundledDartSdk = [_cacheFolder, 'dart-sdk'];

  /// Where the Flutter SDK records its version and its Dart SDK's, under
  /// [_sdkBinFolder].
  static const List<String> _versionFile = [
    _cacheFolder,
    'flutter.version.json',
  ];

  /// Key of the Flutter SDK's version in [_versionFile].
  static const String _flutterVersionKey = 'frameworkVersion';

  /// Key of the Dart SDK's version in [_versionFile].
  static const String _dartVersionKey = 'dartSdkVersion';

  final ProcessRunner _runner;

  /// Creates an SDK probe that launches `flutter` through [_runner].
  const FlutterSdk(this._runner);

  /// Root of the Dart SDK bundled with Flutter, from
  /// `flutter --version --machine`; null when Flutter isn't available or
  /// doesn't report its root.
  Future<String?> dartSdkPath() async {
    final output = await _runner.outputOf(executable, [
      '--version',
      '--machine',
    ]);
    if (output == null) return null;
    final flutterRoot = jsonMapOf(output)?['flutterRoot'];
    if (flutterRoot is! String) return null;
    return p.joinAll([flutterRoot, _sdkBinFolder, ..._bundledDartSdk]);
  }

  /// The root of the Flutter SDK bundling the Dart SDK at [dartSdkPath],
  /// as [dartSdkPath] finds it: the folder holding its [_sdkBinFolder].
  static String flutterRootOf(String dartSdkPath) {
    var root = dartSdkPath;
    for (var level = 0; level <= _bundledDartSdk.length; level++) {
      root = p.dirname(root);
    }
    return root;
  }

  /// The Flutter and Dart versions of the Flutter SDK at [flutterRoot],
  /// read from the version file it keeps, launching nothing; either null
  /// when the file doesn't tell it. Synchronous, for an isolate.
  static ({String? flutter, String? dart}) installedVersionsIn(
    String flutterRoot,
  ) {
    final text = ProjectConfigReader.readIfExistsSync(
      p.joinAll([flutterRoot, _sdkBinFolder, ..._versionFile]),
    );
    final versions = text == null ? null : jsonMapOf(text);
    return (
      flutter: switch (versions?[_flutterVersionKey]) {
        final String version => version,
        _ => null,
      },
      dart: switch (versions?[_dartVersionKey]) {
        final String version => version,
        _ => null,
      },
    );
  }

  /// The Dart tool of the Dart SDK at [sdkPath], as [dartSdkPath] finds
  /// it; [dartExecutable] on the `PATH` without one.
  static Future<String> dartIn(String? sdkPath) async {
    if (sdkPath == null) return dartExecutable;
    final dart = p.join(
      sdkPath,
      _sdkBinFolder,
      Platform.isWindows ? _windowsDartFile : dartExecutable,
    );
    return await File(dart).exists() ? dart : dartExecutable;
  }

  /// [dartExecutable] on the `PATH`, for tools given no Flutter SDK.
  static Future<String> dartOnPath() async => dartExecutable;

  /// Flutter and Dart versions (e.g. `3.24.0`), or null when Flutter isn't
  /// available. Either version is null when the output doesn't show it.
  Future<({String? flutter, String? dart})?> versions() async {
    final output = await _runner.outputOf(executable, ['--version']);
    if (output == null) return null;

    // e.g. "Flutter 3.24.0 • channel stable" ... "Dart 3.5.0 • DevTools 2.37.2"
    return (
      flutter: versionAfter('Flutter', output),
      dart: versionAfter(AppStrings.dart, output),
    );
  }
}
