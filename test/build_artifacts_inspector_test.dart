import 'dart:io';

import 'package:fide/models/flutter_platform.dart';
import 'package:fide/services/build_artifacts_inspector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// Writes a [size]-pixel PNG at [path], creating its folder.
File writePng(String path, int size) => File(path)
  ..createSync(recursive: true)
  ..writeAsBytesSync(img.encodePng(img.Image(width: size, height: size)));

/// Writes the web page linking `favicon.png` and the favicon, [size] pixels.
void writeWebFavicon(String projectPath, int size) {
  File('$projectPath/web/index.html')
    ..createSync(recursive: true)
    ..writeAsStringSync('<link rel="icon" href="favicon.png"/>');
  writePng('$projectPath/web/favicon.png', size);
}

void main() {
  late Directory project;

  setUp(() => project = Directory.systemTemp.createTempSync('fide_build_'));
  tearDown(() => project.deleteSync(recursive: true));

  test('reports an unbuilt project, with no build folder', () async {
    final artifacts = await const BuildArtifactsInspector().inspect(
      project.path,
      FlutterPlatform.linux,
    );

    expect(artifacts.location, isNull);
    expect(artifacts.size, 'Not built');
    expect(artifacts.lastBuildTime, 'Never');
  });

  /// Writes [bytes] bytes at [relative] in the project, last changed at
  /// [modified] when given.
  void writeOutput(String relative, int bytes, {DateTime? modified}) {
    final file = File('${project.path}/$relative')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(bytes, 0));
    if (modified != null) file.setLastModifiedSync(modified);
  }

  test('tells the app a platform built, its own size, never the whole '
      'build folder', () async {
    writeOutput('build/macos/Build/Products/Release/Demo.app/Contents/x', 3072);
    writeOutput('build/macos/Build/Intermediates.noindex/cache', 4096);
    writeOutput('build/web/main.dart.js', 4096);

    final artifacts = await const BuildArtifactsInspector().inspect(
      project.path,
      FlutterPlatform.macos,
    );

    expect(
      artifacts.location,
      '${project.path}/build/macos/Build/Products/Release/Demo.app',
    );
    expect(artifacts.size, '3.0 KB');
  });

  test('picks the newest app among modes and flavors', () async {
    final older = DateTime(2026, 1, 1);
    final newer = DateTime(2026, 6, 1);
    writeOutput(
      'build/app/outputs/flutter-apk/app-free-release.apk',
      2048,
      modified: older,
    );
    writeOutput(
      'build/app/outputs/bundle/paidRelease/app-paid-release.aab',
      3072,
      modified: newer,
    );
    writeOutput(
      'build/app/outputs/flutter-apk/app-free-release.apk.sha1',
      10,
      modified: newer.add(const Duration(days: 1)),
    );

    final artifacts = await const BuildArtifactsInspector().inspect(
      project.path,
      FlutterPlatform.android,
    );

    expect(
      artifacts.location,
      '${project.path}/build/app/outputs/bundle/paidRelease/'
      'app-paid-release.aab',
    );
    expect(artifacts.size, '3.0 KB');
  });

  test("finds Linux's bundle and Windows' runner folder of a mode", () async {
    writeOutput('build/linux/x64/release/bundle/demo', 3072);
    writeOutput('build/linux/x64/release/CMakeFiles/cache', 4096);
    writeOutput('build/windows/x64/runner/Release/demo.exe', 2048);
    writeOutput('build/windows/x64/CMakeFiles/cache', 4096);
    const inspector = BuildArtifactsInspector();

    final linux = await inspector.inspect(project.path, FlutterPlatform.linux);
    final windows = await inspector.inspect(
      project.path,
      FlutterPlatform.windows,
    );

    expect(linux.location, '${project.path}/build/linux/x64/release/bundle');
    expect(linux.size, '3.0 KB');
    expect(
      windows.location,
      '${project.path}/build/windows/x64/runner/Release',
    );
    expect(windows.size, '2.0 KB');
  });

  test('a platform whose folder holds no app is not built', () async {
    writeOutput('build/ios/XCBuildData/cache', 3072);

    final artifacts = await const BuildArtifactsInspector().inspect(
      project.path,
      FlutterPlatform.ios,
    );

    expect(artifacts.location, isNull);
    expect(artifacts.size, 'Not built');
  });

  test('finds the platform output and its size', () async {
    File('${project.path}/build/web/main.dart.js')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(2048, 0));

    final artifacts = await const BuildArtifactsInspector().inspect(
      project.path,
      FlutterPlatform.web,
    );

    expect(artifacts.location, '${project.path}/build/web');
    expect(artifacts.size, '2.0 KB');
    expect(artifacts.lastBuildTime, isNot(anyOf('Never', 'Unknown')));
  });

  test('picks the sharpest platform icon for the whole project', () async {
    const inspector = BuildArtifactsInspector();
    expect(await inspector.projectIconPath(project.path), isNull);

    writeWebFavicon(project.path, 16);
    const set = 'macos/Runner/Assets.xcassets/AppIcon.appiconset';
    File('${project.path}/$set/Contents.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '{"images": ['
        '{"size": "16x16", "scale": "1x", "filename": "small.png"},'
        '{"size": "512x512", "scale": "1x", "filename": "brand.png"}]}',
      );
    writePng('${project.path}/$set/small.png', 16);
    final macIcon = writePng('${project.path}/$set/brand.png', 512);

    // The file Contents.json names, not a template file name
    expect(await inspector.projectIconPath(project.path), macIcon.path);
  });
}
