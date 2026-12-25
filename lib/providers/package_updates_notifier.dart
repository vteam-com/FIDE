import 'dart:isolate';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/changelog.dart';
import 'package:fide/models/dead_package_report.dart';
import 'package:fide/models/dependency_version.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/package_cascade.dart';
import 'package:fide/models/package_lists.dart';
import 'package:fide/models/package_resolution.dart';
import 'package:fide/models/package_risks.dart';
import 'package:fide/models/package_usage.dart';
import 'package:fide/models/packages_health.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/providers/action_guard.dart';
import 'package:fide/providers/disk_usage_providers.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/project_analysis_provider.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/project_metrics_notifier.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/dead_package_analyzer.dart';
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

/// The open project's pubspec.yaml as [packageUpdatesProvider]'s check
/// left it, read again after each check (an upgrade or a removal changes
/// it); null without a project or a pubspec. Kept, so
/// [packageRisksProvider] and [packageHealthProvider] share one read.
final checkedPubspecProvider = FutureProvider<Pubspec?>((ref) async {
  final projectPath = ref.watch(currentProjectPathProvider);
  await ref.watch(packageUpdatesProvider.future);
  if (projectPath == null) return null;
  return ref.read(projectConfigReaderProvider).pubspec(projectPath);
}, retry: (_, _) => null);

/// The open project's packages at risk and weak ones, from
/// [packageUpdatesProvider]'s check and [packageHealthProvider], each at
/// its line of pubspec.yaml; null without a project. Part of the
/// project's quality, which they lower.
final packageRisksProvider = FutureProvider<PackageRisks?>((ref) async {
  final projectPath = ref.watch(currentProjectPathProvider);
  final report = await ref.watch(packageUpdatesProvider.future);
  final health = await ref.watch(packageHealthProvider.future);
  final pubspec = await ref.watch(checkedPubspecProvider.future);
  if (projectPath == null || report == null) return null;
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
  final pubspec = await ref.watch(checkedPubspecProvider.future);
  if (projectPath == null || report == null) return null;
  // The SDK's, path and git packages have no pub.dev listing, or another's
  bool isHosted(PubOutdatedPackage package) =>
      DependencyVersion.fromPubspec(pubspec?.declared(package.name)).isHosted;
  return PackagesHealth(
    await ref.read(packageHealthServiceProvider).read([
      for (final package in report.declared)
        if (package.current != null && isHosted(package)) package,
    ]),
    dartDeclared: pubspec?.environment[Pubspec.sdkKey]?.toString(),
    flutterDeclared: pubspec?.environment[Pubspec.flutterKey]?.toString(),
  );
}, retry: (_, _) => null);

/// What the open project's resolution tells ([PackageResolution]): who
/// holds each newer version back, the `dependency_overrides` pub reads,
/// and what each Upgrade and Override takes with it; read offline once
/// [packageUpdatesProvider]'s check is done; null without a project.
/// Kept, so the Packages tab's rows, reviews and findings share one read.
final packageResolutionProvider = FutureProvider<PackageResolution?>((
  ref,
) async {
  final projectPath = ref.watch(currentProjectPathProvider);
  final report = await ref.watch(packageUpdatesProvider.future);
  if (projectPath == null || report == null) return null;
  return ref.read(packageResolutionReaderProvider).read(projectPath, report);
}, retry: (_, _) => null);

/// The dependencies of the current project's pubspec.yaml nothing uses,
/// or null without a project: listed by the Packages tab and part of the
/// project's quality; run again once saves pause and after a removal, one
/// run at a time, off the UI thread.
final deadPackagesProvider = isolatedAnalysisProvider(
  deadPackageAnalyzerProvider,
  (analyzer, projectPath) => analyzer.analyze(projectPath),
);

/// The open project's packages sorted into the Packages tab's lists, the
/// one sorting its badge, card and lists and the overview count; null
/// until [packageUpdatesProvider]'s check is done. Reads the check and
/// [deadPackagesProvider] through [watchFollowed], so the tab's badge
/// never starts them.
final packageListsProvider = Provider<PackageLists?>((ref) {
  final report = watchFollowed<AsyncValue<PubOutdated?>, PubOutdated?>(
    ref,
    packageUpdatesProvider,
    (updates) => updates.value,
    none: null,
  );
  if (report == null) return null;
  final dead =
      watchFollowed<AsyncValue<DeadPackageReport?>, DeadPackageReport?>(
        ref,
        deadPackagesProvider,
        (analysis) => analysis.value,
        none: null,
      );
  final metrics = ref.watch(projectMetricsProvider);
  return PackageLists.of(
    report,
    isHosted: metrics.isHostedPackage,
    isDead: (name) => dead?.of(name) != null,
  );
});

/// How many packages the Packages tab lists to act on, its badge: the
/// dead ones to remove and those to review; none until the check is done.
final packagesToActOnCountProvider = Provider<int>(
  (ref) => ref.watch(packageListsProvider)?.actionable ?? 0,
);

/// How much the open project uses the package of a name: the files
/// importing it, the names they use and the share of its code those
/// reach; null without a project or before `pub get` resolved it. Read
/// off the UI thread when the package's review opens, dropped as it
/// closes, so reopening it reads the files as they are then.
final packageUsageProvider = FutureProvider.autoDispose
    .family<PackageUsage?, String>((ref, name) {
      final projectPath = ref.watch(currentProjectPathProvider);
      if (projectPath == null) return null;
      final analyzer = ref.watch(packageUsageAnalyzerProvider);
      return Isolate.run(() => analyzer.analyze(projectPath, name));
    });

/// Whether the packages' check, the search for dead packages (waiting
/// its turn among the quality's analyses), the read of their health or
/// of their resolution, or the measure of the disk usage runs, as the
/// Packages tab rings its icon whichever tab is selected, until its badge
/// counts all it will: followed, so the tab never starts any.
final packagesBusyProvider = followAnyLoading([
  packageUpdatesProvider,
  deadPackagesProvider,
  packageHealthProvider,
  packageResolutionProvider,
  projectDiskUsageProvider,
  sharedDiskUsageProvider,
]);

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
/// at once or one at a time, overrides one something holds back, or
/// removes the dead ones.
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
  Future<ActionOutcome?> upgrade([Iterable<PubOutdatedPackage>? packages]) =>
      _change(PackageStrings.upgradeThePackages, (projectPath, _) async {
        final maintenance = ref.read(projectMaintenanceServiceProvider);
        final upgraded = packages == null
            ? await maintenance.upgradeToResolvable(projectPath)
            : await maintenance.upgrade(projectPath, packages);
        return switch (upgraded) {
          [] => const ActionOutcome.info(
            PackageStrings.packagesAtLatestResolvable,
          ),
          [final one] => ActionOutcome.success(
            PackageStrings.upgradedPackage(one.name, '${one.resolvable}'),
          ),
          _ => ActionOutcome.success(
            PackageStrings.upgradedPackages(
              upgraded.length.count(AppStrings.packageNoun),
            ),
          ),
        };
      });

  /// Raises [package] and the packages its new version needs raised with
  /// it ([cascade]) to their resolvable versions in pubspec.yaml, in one
  /// `pub get`, then checks again; a resolution pub can't make leaves
  /// pubspec.yaml unchanged. Null without a project.
  Future<ActionOutcome?> upgradeWith(
    PubOutdatedPackage package,
    PackageCascade cascade,
  ) => _change(PackageStrings.upgradeThePackages, (projectPath, _) async {
    final upgraded = await ref.read(projectMaintenanceServiceProvider).upgrade(
      projectPath,
      [package, ...cascade.packages],
    );
    return upgraded.isEmpty
        ? const ActionOutcome.info(PackageStrings.packagesAtLatestResolvable)
        : ActionOutcome.success(
            PackageStrings.upgradedPackage(
              package.name,
              cascade.withMoves('${package.resolvable}'),
            ),
          );
  });

  /// Forces [package] to its latest version in the `dependency_overrides`
  /// pub reads, whatever holds it back, with the packages it needs forced
  /// too ([cascade]), and gets them, then checks again; a resolution pub
  /// can't make leaves the file unchanged. Null without a project.
  Future<ActionOutcome?> overrideLatest(
    PubOutdatedPackage package, [
    PackageCascade cascade = PackageCascade.none,
  ]) async {
    final latest = package.latest;
    if (latest == null) return null;
    final maintenance = ref.read(projectMaintenanceServiceProvider);
    return _change(
      PackageStrings.overrideThePackage,
      file: maintenance.overridesFile,
      (projectPath, file) async {
        await maintenance.overrideVersions(projectPath, {
          package.name: latest,
          for (final move in cascade.moves) move.package.name: move.to,
        });
        return ActionOutcome.success(
          PackageStrings.overrodePackage(
            package.name,
            cascade.withMoves(latest),
            file,
          ),
        );
      },
    );
  }

  /// Removes [names] from pubspec.yaml, every dead package code may
  /// remove (plugins left to the user) when null, found again so what is
  /// dead now goes, then gets the others and checks again; pubspec.yaml is
  /// put back when pub fails. Null without a project.
  Future<ActionOutcome?> remove([Iterable<String>? names]) async {
    final analyzer = ref.read(deadPackageAnalyzerProvider);
    try {
      return await _change(PackageStrings.removeThePackages, (
        projectPath,
        _,
      ) async {
        final removed = await ref
            .read(projectMaintenanceServiceProvider)
            .removeDependencies(
              projectPath,
              names ?? await _deadNames(analyzer, projectPath),
            );
        return switch (removed) {
          [] => const ActionOutcome.info(PackageStrings.noPackageToRemove),
          _ => ActionOutcome.success(
            PackageStrings.removedPackages(removed.join(', ')),
          ),
        };
      });
    } finally {
      ref.invalidate(deadPackagesProvider);
    }
  }

  /// The names of the dead packages [analyzer] finds in [projectPath]
  /// now, off the UI thread. Static so the isolate's closure captures
  /// these two alone: a closure in an instance method carries the
  /// notifier, whose futures no isolate can be sent.
  static Future<List<String>> _deadNames(
    DeadPackageAnalyzer analyzer,
    String projectPath,
  ) async => (await Isolate.run(() => analyzer.analyze(projectPath))).names;

  /// The outcome of [task] changing the open project through [_guarded],
  /// failing to [failure], given the project's path and the file it
  /// changes: the one [file] names for the project, pubspec.yaml unless
  /// given. The updates are checked again however it ends; null without
  /// a project.
  Future<ActionOutcome?> _change(
    String failure,
    Future<ActionOutcome> Function(String projectPath, String file) task, {
    Future<String> Function(String projectPath)? file,
  }) async {
    final projectPath = ref.read(currentProjectPathProvider);
    if (projectPath == null) return null;
    try {
      final changed = await file?.call(projectPath) ?? Pubspec.fileName;
      return await _guarded(
        failure,
        file: changed,
        () => task(projectPath, changed),
      );
    } finally {
      check();
    }
  }

  /// The outcome of [task], a change to [file], pubspec.yaml unless
  /// given, through [ActionGuard.run], failing to [failure]; pub unable to
  /// resolve it tells so ([_unresolved]).
  static Future<ActionOutcome> _guarded(
    String failure,
    Future<ActionOutcome> Function() task, {
    String file = Pubspec.fileName,
  }) => ActionGuard.run(failure, () async {
    try {
      return await task();
    } on VersionConflictException catch (conflict) {
      return _unresolved(conflict, file);
    }
  });

  /// The failure of a change to [file] pub can't resolve, which leaves it
  /// unchanged.
  static ActionOutcome _unresolved(
    VersionConflictException conflict,
    String file,
  ) => ActionOutcome.failure(
    PackageStrings.pubCouldNotResolve(file, conflict.summary),
  );
}
