import 'package:fide/models/folder_size.dart';
import 'package:fide/models/pub_cache_gc_report.dart';

/// How much disk what every Flutter project shares takes: the Flutter
/// SDK, the Dart SDK it bundles, the pub cache holding every project's
/// packages, and the Dart analysis server's cache, each null when not
/// found.
class SharedDiskUsage {
  /// Creates the shared disk usage.
  const SharedDiskUsage({
    this.flutterSdk,
    this.dartSdk,
    this.pubCache,
    this.analysisCache,
    this.unused,
  });

  /// The Flutter SDK.
  final FolderSize? flutterSdk;

  /// The Dart SDK, bundled inside [flutterSdk], so counted in it.
  final FolderSize? dartSdk;

  /// The pub cache, every project's packages at every version resolved.
  final FolderSize? pubCache;

  /// The Dart analysis server's cache, shared by FIDE and the editors,
  /// pruned by the server itself.
  final FolderSize? analysisCache;

  /// What `dart pub cache gc` would delete from [pubCache]; null when it
  /// couldn't tell.
  final PubCacheGcReport? unused;

  /// The bytes they take together, [dartSdk] counted in [flutterSdk].
  int get totalBytes => [
    flutterSdk,
    pubCache,
    analysisCache,
  ].fold(0, (sum, folder) => sum + (folder?.bytes ?? 0));

  @override
  bool operator ==(Object other) =>
      other is SharedDiskUsage &&
      other.flutterSdk == flutterSdk &&
      other.dartSdk == dartSdk &&
      other.pubCache == pubCache &&
      other.analysisCache == analysisCache &&
      other.unused == unused;

  @override
  int get hashCode =>
      Object.hash(flutterSdk, dartSdk, pubCache, analysisCache, unused);
}
