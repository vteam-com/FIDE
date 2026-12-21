import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/byte_size.dart';
import 'package:fide/models/project_disk_usage.dart';
import 'package:fide/models/shared_disk_usage.dart';
import 'package:fide/providers/action_guard.dart';
import 'package:fide/providers/build_service_providers.dart';
import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/services/disk_usage_reader.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/pub_cache_service.dart';
import 'package:fide/services/pub_dev.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [DiskUsageReader] measuring folders off the UI thread.
final diskUsageReaderProvider = Provider<DiskUsageReader>(
  (_) => const DiskUsageReader(),
);

/// Provides the [PubCacheService] pruning the pub cache, through the
/// Dart tool bundled with Flutter.
final pubCacheServiceProvider = Provider<PubCacheService>(
  (ref) => PubCacheService(
    ref.watch(processRunnerProvider),
    () => ref.read(bundledDartProvider.future),
    ref.watch(diskUsageReaderProvider),
  ),
);

/// How much disk the open project's folder takes, by top folder; null
/// without a project. Measured when the Packages tab first shows it, then
/// again by its refresh and after a clean; kept, so the tab's ring shows
/// it whichever tab is selected.
final projectDiskUsageProvider = FutureProvider<ProjectDiskUsage?>((ref) {
  final projectPath = ref.watch(currentProjectPathProvider);
  if (projectPath == null) return null;
  return ref.read(diskUsageReaderProvider).project(projectPath);
}, retry: (_, _) => null);

/// How much disk what every project shares takes: the SDKs, the pub cache
/// and the analysis cache, with what pruning the pub cache would free.
/// Kept, as the project's disk usage is.
final sharedDiskUsageProvider =
    AsyncNotifierProvider<SharedDiskUsageNotifier, SharedDiskUsage>(
      SharedDiskUsageNotifier.new,
      retry: (_, _) => null,
    );

/// Measures the folders every project shares, and prunes the pub cache.
class SharedDiskUsageNotifier extends AsyncNotifier<SharedDiskUsage> {
  @override
  Future<SharedDiskUsage> build() async {
    final dartSdk = await ref.watch(dartSdkPathProvider.future);
    final flutterSdk = dartSdk == null
        ? null
        : FlutterSdk.flutterRootOf(dartSdk);
    final environment = Platform.environment;
    final pubCache = PubDev.defaultPubCache(environment);
    final analysisCache = DiskUsageReader.analysisCacheOf(environment);
    final (sizes, unused) = await (
      ref.read(diskUsageReaderProvider).sizesOf([
        ?flutterSdk,
        ?dartSdk,
        ?pubCache,
        ?analysisCache,
      ]),
      ref.read(pubCacheServiceProvider).unused(),
    ).wait;
    return SharedDiskUsage(
      flutterSdk: sizes[flutterSdk],
      dartSdk: sizes[dartSdk],
      pubCache: sizes[pubCache],
      analysisCache: sizes[analysisCache],
      unused: unused,
    );
  }

  /// Deletes the package versions none of the projects pub knows of
  /// uses (`dart pub cache gc`), then measures again.
  Future<ActionOutcome> removeUnused() async {
    final freed = state.value?.unused?.bytes;
    try {
      return await ActionGuard.run(
        PackageStrings.removeTheUnusedPackages,
        () async {
          await ref.read(pubCacheServiceProvider).removeUnused();
          return ActionOutcome.success(
            freed == null
                ? PackageStrings.unusedPackagesRemoved
                : PackageStrings.freed(freed.readableSize),
          );
        },
      );
    } finally {
      ref.invalidateSelf();
    }
  }
}

/// Measures the open project's folder and the shared folders again.
void measureDiskUsage(WidgetRef ref) {
  ref
    ..invalidate(projectDiskUsageProvider)
    ..invalidate(sharedDiskUsageProvider);
}
