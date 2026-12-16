import 'dart:io';
import 'dart:isolate';

import 'package:fcheck/fcheck.dart';
import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/build_artifacts.dart';
import 'package:fide/models/build_outputs.dart';
import 'package:fide/models/byte_size.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/relative_time.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

/// Reads a project's build output for the Run & Debug tab, and its app
/// icon for the project overview.
class BuildArtifactsInspector {
  static final Logger _logger = Logger('BuildArtifactsInspector');

  /// Shown for a size or time that can't be read.
  static const String _unknown = 'Unknown';

  /// Shown for the last build of a platform never built.
  static const String _never = 'Never';

  /// How many folders down an app's entries tell when it last changed,
  /// deep enough to reach a macOS app's `Contents/MacOS/<executable>`.
  static const int _changeDepth = 3;

  /// Platforms whose icon best represents the whole app, sharpest first.
  static const List<FlutterPlatform> _projectIconPlatforms = [
    FlutterPlatform.ios,
    FlutterPlatform.macos,
    FlutterPlatform.android,
    FlutterPlatform.web,
    FlutterPlatform.windows,
  ];

  /// Creates an inspector.
  const BuildArtifactsInspector();

  /// The project's app icon from whichever platform has one, or null.
  Future<String?> projectIconPath(String projectPath) async {
    final report = await _slots(projectPath);
    for (final platform in _projectIconPlatforms) {
      final iconPath = iconOf(report, projectPath, platform);
      if (iconPath != null) return iconPath;
    }
    return null;
  }

  /// The sharpest icon of [platform] among [report]'s slots, as an
  /// absolute path in [projectPath]; null when no slot is filled. Icons
  /// still showing Flutter's default come last.
  static String? iconOf(
    AppIconReport report,
    String projectPath,
    FlutterPlatform platform,
  ) {
    AppIconSlot? best;
    for (final slot in report.slots) {
      if (slot.platform.name != platform.name || !slot.isFilled) continue;
      final current = best;
      if (current == null ||
          (current.isFlutterDefault && !slot.isFlutterDefault) ||
          (current.isFlutterDefault == slot.isFlutterDefault &&
              slot.file!.width > current.file!.width)) {
        best = slot;
      }
    }
    final path = best?.filePath;
    return path == null ? null : p.join(projectPath, path);
  }

  /// The icon slots of the project in [projectPath], read off the UI
  /// thread, without telling Flutter's default icons.
  static Future<AppIconReport> _slots(String projectPath) => Isolate.run(
    () => const AppIconChecker().inspect(
      Directory(projectPath),
      detectFlutterDefaults: false,
    ),
  );

  /// Describes [platform]'s app built in [projectPath]: the newest of
  /// those its builds and runs left ([BuildOutputs]), such as one flavor's
  /// APK or one mode's macOS app, with its own size and when it was built;
  /// read off the UI thread.
  Future<BuildArtifacts> inspect(
    String projectPath,
    FlutterPlatform platform,
  ) async {
    final buildDir = ProjectPaths(projectPath).buildDir;
    final _Output? output;
    try {
      output = await Isolate.run(() => _newestOutput(buildDir, platform));
    } on FileSystemException catch (e) {
      _logger.warning('Build output of ${platform.name} not read: $e');
      return const BuildArtifacts(size: _unknown, lastBuildTime: _unknown);
    }
    if (output == null) {
      return const BuildArtifacts(
        size: AppStrings.notBuilt,
        lastBuildTime: _never,
      );
    }
    return BuildArtifacts(
      location: output.path,
      size: output.bytes.readableSize,
      lastBuildTime: output.modified.toSecond,
    );
  }

  /// The newest app [platform] left under [buildDir], meant for an
  /// isolate; null when none is there. The apps are told apart by when
  /// their top entries changed ([_changedAt]), and only the newest is
  /// measured whole, as an app bundle holds thousands of files.
  static _Output? _newestOutput(String buildDir, FlutterPlatform platform) {
    final root = Directory(p.joinAll([buildDir, ...platform.outputRoot]));
    if (!root.existsSync()) return null;
    final outputs = platform.isOutputRoot
        ? [root]
        : _outputsUnder(root, platform, 1);
    final byNewest = [
      for (final output in outputs) (output, _changedAt(output)),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    // An empty folder is no app, so the next newest is measured instead
    for (final (output, _) in byNewest) {
      if (_measure(output) case final measured?) return measured;
    }
    return null;
  }

  /// When [output], a file or a folder, last changed, as told by itself
  /// and its entries [_changeDepth] folders down: a build rewrites an
  /// app's executable and manifest, such as `Contents/MacOS` and
  /// `Contents/Info.plist`, without listing the whole bundle.
  static DateTime _changedAt(FileSystemEntity output) {
    var latest = output.statSync().modified;
    void visit(Directory folder, int depth) {
      for (final entry in folder.listSync(followLinks: false)) {
        final modified = entry.statSync().modified;
        if (modified.isAfter(latest)) latest = modified;
        if (entry is Directory && depth < _changeDepth) visit(entry, depth + 1);
      }
    }

    if (output is Directory) visit(output, 1);
    return latest;
  }

  /// The apps [platform] left in [folder], [depth] folders under its
  /// output root, looking no deeper than [BuildOutputs.maxOutputDepth]
  /// nor inside an app.
  static List<FileSystemEntity> _outputsUnder(
    Directory folder,
    FlutterPlatform platform,
    int depth,
  ) => [
    for (final entry in folder.listSync(followLinks: false))
      if (platform.isOutput(entry.path, isDirectory: entry is Directory))
        entry
      else if (entry is Directory && depth < BuildOutputs.maxOutputDepth)
        ..._outputsUnder(entry, platform, depth + 1),
  ];

  /// The size of [output], a file or a folder, and when it last changed,
  /// its files summed and their newest time taken; null for an empty
  /// folder. Links are not followed, so no file counts twice.
  static _Output? _measure(FileSystemEntity output) {
    var bytes = 0;
    DateTime? latest;
    final files = output is Directory
        ? output.listSync(recursive: true, followLinks: false)
        : [output];
    for (final file in files.whereType<File>()) {
      final stat = file.statSync();
      bytes += stat.size;
      if (latest == null || stat.modified.isAfter(latest)) {
        latest = stat.modified;
      }
    }
    return latest == null
        ? null
        : (path: output.path, bytes: bytes, modified: latest);
  }
}

/// An app built: where it is, its size in bytes and when it last changed.
typedef _Output = ({String path, int bytes, DateTime modified});
