import 'package:fide/models/file_extension.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:path/path.dart' as p;

/// Where `flutter build` and `flutter run` leave each platform's app
/// under the project's `build/` folder, so the Run & Debug tab tells the
/// app itself, its own path and size, never the whole build folder.
extension BuildOutputs on FlutterPlatform {
  /// How deep under [outputRoot] an app is looked for: Linux's and
  /// Windows' sit three folders down (`x64/release/bundle`).
  static const int maxOutputDepth = 3;

  /// The folder of Windows' runner, holding one folder per build mode.
  static const String _windowsRunner = 'runner';

  /// The folders a Windows build mode leaves its app in.
  static const Set<String> _windowsModes = {'Debug', 'Profile', 'Release'};

  /// The folder Linux leaves its app in, under its architecture and mode.
  static const String _linuxBundle = 'bundle';

  /// The folders under `build/` holding this platform's apps.
  List<String> get outputRoot => switch (this) {
    FlutterPlatform.android => const ['app', 'outputs'],
    FlutterPlatform.macos => const ['macos', 'Build', 'Products'],
    _ => [name],
  };

  /// Whether [outputRoot] itself is the app, as web's folder is.
  bool get isOutputRoot => this == FlutterPlatform.web;

  /// Whether the entry at [path] under [outputRoot], a folder when
  /// [isDirectory], is an app this platform built: an APK or App Bundle
  /// on Android (any flavor), an app bundle or IPA on iOS, an app bundle
  /// on macOS, a mode's bundle on Linux, a mode's runner folder on
  /// Windows.
  bool isOutput(String path, {required bool isDirectory}) {
    final extension = fileExtensionOf(path);
    final name = p.basename(path);
    return switch (this) {
      FlutterPlatform.android =>
        !isDirectory &&
            (extension == FileExtension.apk || extension == FileExtension.aab),
      FlutterPlatform.ios =>
        isDirectory
            ? extension == FileExtension.app
            : extension == FileExtension.ipa,
      FlutterPlatform.macos => isDirectory && extension == FileExtension.app,
      FlutterPlatform.linux => isDirectory && name == _linuxBundle,
      FlutterPlatform.windows =>
        isDirectory &&
            _windowsModes.contains(name) &&
            p.basename(p.dirname(path)) == _windowsRunner,
      FlutterPlatform.web => false,
    };
  }
}
