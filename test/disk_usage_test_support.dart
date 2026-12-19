import 'package:fide/constants/constants.dart';
import 'package:fide/models/folder_size.dart';
import 'package:fide/models/project_disk_usage.dart';
import 'package:fide/models/pub_cache_gc_report.dart';
import 'package:fide/providers/build_service_providers.dart';
import 'package:fide/providers/disk_usage_providers.dart';
import 'package:fide/services/disk_usage_reader.dart';
import 'package:fide/services/pub_cache_service.dart';
import 'package:flutter_riverpod/misc.dart';

/// The Dart SDK the fakes find, bundled in [fakeFlutterSdk].
const String fakeDartSdk = '/sdk/flutter/bin/cache/dart-sdk';

/// The Flutter SDK the fakes find.
const String fakeFlutterSdk = '/sdk/flutter';

/// A megabyte, as the fakes count sizes.
const int megabyte = AppMetric.bytesPerMegabyte;

/// What every shared folder takes, as the fakes measure it.
const int sharedFolderBytes = 2 * megabyte;

/// The overrides measuring the disk with fakes, so a test building the
/// Packages tab runs neither `flutter --version`, nor pub, nor a walk of
/// the real disk: [project] for the project folder, every shared folder
/// [sharedBytes], and the pub cache holding [unused] packages no project
/// uses.
List<Override> fakeDiskUsageOverrides({
  ProjectDiskUsage project = const ProjectDiskUsage(
    root: '/demo',
    folders: [],
    filesBytes: 0,
  ),
  int sharedBytes = sharedFolderBytes,
  PubCacheGcReport? unused,
  FakePubCache? pubCache,
}) => [
  dartSdkPathProvider.overrideWith((_) async => fakeDartSdk),
  diskUsageReaderProvider.overrideWithValue(
    FakeDiskUsageReader(project, sharedBytes),
  ),
  pubCacheServiceProvider.overrideWithValue(pubCache ?? FakePubCache(unused)),
];

/// A [DiskUsageReader] measuring nothing on disk: the project as given,
/// every other folder [sharedBytes].
class FakeDiskUsageReader implements DiskUsageReader {
  /// Creates the reader answering [_project] and [_sharedBytes].
  FakeDiskUsageReader(this._project, this._sharedBytes);

  final ProjectDiskUsage _project;
  final int _sharedBytes;

  @override
  Future<ProjectDiskUsage> project(String root) async => _project;

  @override
  Future<Map<String, FolderSize>> sizesOf(List<String> paths) async => {
    for (final path in paths) path: FolderSize(path, _sharedBytes),
  };

  @override
  Future<int> totalOf(List<String> paths) async => paths.length;
}

/// A [PubCacheService] answering [unused], counting its prunes.
class FakePubCache implements PubCacheService {
  /// Creates the pub cache holding [_unused].
  FakePubCache(this._unused);

  PubCacheGcReport? _unused;

  /// How many times [removeUnused] ran.
  int prunes = 0;

  @override
  Future<PubCacheGcReport?> unused() async => _unused;

  @override
  Future<void> removeUnused() async {
    prunes++;
    _unused = null;
  }
}
