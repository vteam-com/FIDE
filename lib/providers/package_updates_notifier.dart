import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/changelog.dart';
import 'package:fide/models/dependency_version.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/package_risks.dart';
import 'package:fide/models/packages_health.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/project_maintenance_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What `flutter pub outdated` reports for the open project, null without
/// one: checked when first read, as the overview's Packages card reads it
/// when the project opens, so the user hears of updates without asking;
/// checked again by [PackageUpdatesNotifier.check] and after each
/// upgrade. Kept, so the overview and the Packages view share one check.
/// A failed check, such as offline, waits for the next one rather than
/// retrying.
final packageUpdatesProvider =
    AsyncNotifierProvider<PackageUpdatesNotifier, PubOutdated?>(
      PackageUpdatesNotifier.new,
      retry: (_, _) => null,
    );

/// The open project's packages at risk and weak ones, from
/// [packageUpdatesProvider]'s check and [packageHealthProvider], each at
/// its line of pubspec.yaml; null without a project. Part of the
/// project's quality, which they lower.
final packageRisksProvider = FutureProvider<PackageRisks?>((ref) async {
  final projectPath = ref.watch(currentProjectPathProvider);
  final report = await ref.watch(packageUpdatesProvider.future);
  final health = await ref.watch(packageHealthProvider.future);
  if (projectPath == null || report == null) return null;
  final pubspec = await ref
      .read(projectConfigReaderProvider)
      .pubspec(projectPath);
  return PackageRisks.of(
    report,
    pubspecPath: ProjectPaths(projectPath).pubspec,
    weak: health?.weak ?? const [],
    lines: pubspec?.dependencyLines ?? const {},
  );
}, retry: (_, _) => null);

/// How sound the open project's declared pub.dev packages are (their last
/// release, the SDKs they require, their pub points), read once
/// [packageUpdatesProvider]'s check has refreshed pub's version listings;
/// null without a project. Kept, so the Packages view, its tab's ring and
/// the quality share one read. What can't be read, such as offline, is
/// left unknown, costing nothing.
final packageHealthProvider = FutureProvider<PackagesHealth?>((ref) async {
  final projectPath = ref.watch(currentProjectPathProvider);
  final report = await ref.watch(packageUpdatesProvider.future);
  if (projectPath == null || report == null) return null;
  final pubspec = await ref
      .read(projectConfigReaderProvider)
      .pubspec(projectPath);
  // The SDK's, path and git packages have no pub.dev listing, or another's
  bool isHosted(PubOutdatedPackage package) => DependencyVersion.fromPubspec(
    pubspec?.dependencies[package.name] ??
        pubspec?.devDependencies[package.name],
  ).isHosted;
  return PackagesHealth(
    await ref.read(packageHealthServiceProvider).read([
      for (final package in report.declared)
        if (package.current != null && isHosted(package)) package,
    ]),
    dartDeclared: pubspec?.environment['sdk']?.toString(),
    flutterDeclared: pubspec?.environment[Pubspec.flutterKey]?.toString(),
  );
}, retry: (_, _) => null);

/// Whether the packages' check or the read of their health runs, as the
/// Packages tab rings its icon whichever tab is selected: followed, so the
/// tab never starts either.
final packagesBusyProvider = Provider<bool>(
  (ref) => ref.watch(_checkBusyProvider) || ref.watch(_healthBusyProvider),
);

/// Whether [packageUpdatesProvider]'s check runs, once created.
final _checkBusyProvider = followBusy(
  packageUpdatesProvider,
  (updates) => updates.isLoading,
);

/// Whether [packageHealthProvider]'s read runs, once created.
final _healthBusyProvider = followBusy(
  packageHealthProvider,
  (health) => health.isLoading,
);

/// The changelog of a pub.dev package at a version, listing its releases
/// up to that version; null when the package has none. Kept for the
/// session, as a version's changelog never changes.
final packageChangelogProvider =
    FutureProvider.family<Changelog?, ({String name, String version})>(
      (ref, package) => ref
          .read(packageChangelogServiceProvider)
          .read(package.name, package.version),
      retry: (_, _) => null,
    );

/// Checks the open project's packages for updates, and upgrades them, all
/// at once or one at a time.
class PackageUpdatesNotifier extends AsyncNotifier<PubOutdated?> {
  @override
  Future<PubOutdated?> build() async {
    final projectPath = ref.watch(currentProjectPathProvider);
    if (projectPath == null) return null;
    return ref.read(projectMaintenanceServiceProvider).outdated(projectPath);
  }

  /// Checks for updates again, keeping the last report meanwhile.
  void check() => ref.invalidateSelf();

  /// Raises [packages], every upgradable one when null, to its latest
  /// resolvable version in pubspec.yaml and gets them, then checks again;
  /// a resolution pub can't make leaves pubspec.yaml unchanged. Null
  /// without a project.
  Future<ActionOutcome?> upgrade([
    Iterable<PubOutdatedPackage>? packages,
  ]) async {
    final projectPath = ref.read(currentProjectPathProvider);
    if (projectPath == null) return null;
    final maintenance = ref.read(projectMaintenanceServiceProvider);
    try {
      final upgraded = packages == null
          ? await maintenance.upgradeToResolvable(projectPath)
          : await maintenance.upgrade(projectPath, packages);
      return switch (upgraded) {
        [] => const ActionOutcome.info(
          'Every package is at its latest resolvable version',
        ),
        [final one] => ActionOutcome.success(
          'Upgraded ${one.name} to ${one.resolvable}',
        ),
        _ => ActionOutcome.success(
          'Upgraded ${upgraded.length.count('package')}',
        ),
      };
    } on VersionConflictException catch (conflict) {
      return ActionOutcome.failure(
        'Pub could not resolve the dependencies, so pubspec.yaml is '
        'unchanged: ${conflict.summary}',
      );
    } on MaintenanceException catch (error) {
      return ActionOutcome.failure('Error upgrading packages: $error');
    } finally {
      check();
    }
  }
}
