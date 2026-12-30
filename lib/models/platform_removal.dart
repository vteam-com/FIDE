import 'package:fide/models/flutter_platform.dart';
import 'package:path/path.dart' as p;

/// What removing [platform] from a project deletes for good: the files of
/// its folder Git holds no copy of, so discarding the change brings back
/// all but these.
class PlatformRemoval {
  /// Creates the removal of [platform], in a Git repository when [isInGit],
  /// losing the files [lost].
  const PlatformRemoval(
    this.platform, {
    required this.isInGit,
    this.lost = const [],
  });

  /// The removal of [platform] whose folder has [notInGit], the paths, from
  /// it, of the files Git holds no copy of; null outside a repository.
  factory PlatformRemoval.of(FlutterPlatform platform, Set<String>? notInGit) =>
      PlatformRemoval(
        platform,
        isInGit: notInGit != null,
        lost: [
          for (final path in {...?notInGit}.toList()..sort())
            if (!isRegenerated(path)) '${platform.name}/$path',
        ],
      );

  /// The folders the Flutter tool, Gradle, Xcode and CocoaPods write again
  /// as they build.
  static const Set<String> _regeneratedFolders = {
    '.build',
    '.cxx',
    '.gradle',
    '.idea',
    '.kotlin',
    '.swiftpm',
    '.symlinks',
    'DerivedData',
    'Pods',
    'build',
    'captures',
    'ephemeral',
    'xcuserdata',
  };

  /// The files they write again.
  static const Set<String> _regeneratedFiles = {
    '.DS_Store',
    '.last_build_id',
    'Generated.xcconfig',
    'flutter_export_environment.sh',
    'gradle-wrapper.jar',
    'gradlew',
    'gradlew.bat',
    'local.properties',
  };

  /// The name, before its extension, of the files registering the plugins.
  static const String _registrant = 'GeneratedPluginRegistrant';

  /// The extension of the module files IntelliJ writes.
  static const String _moduleExtension = '.iml';

  /// The platform removed.
  final FlutterPlatform platform;

  /// Whether the project is in a Git repository, which holds its other
  /// files.
  final bool isInGit;

  /// The files of the platform's folder lost for good, by path from the
  /// project's root, such as a signing key Git is told to ignore; empty
  /// outside a repository, where all of them are.
  final List<String> lost;

  /// Whether Git brings back all the removal deletes.
  bool get isUndoable => isInGit && lost.isEmpty;

  /// Whether the file at [path], with `/` separators, is one a build
  /// writes again, so deleting it loses nothing.
  static bool isRegenerated(String path) {
    final names = p.posix.split(path);
    final name = names.removeLast();
    return names.any(_regeneratedFolders.contains) ||
        _regeneratedFiles.contains(name) ||
        p.posix.basenameWithoutExtension(name) == _registrant ||
        p.posix.extension(name) == _moduleExtension;
  }
}
