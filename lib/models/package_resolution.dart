import 'package:fide/models/package_cascade.dart';
import 'package:fide/models/package_holds.dart';
import 'package:fide/models/package_manifest.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pubspec.dart';
import 'package:flutter/foundation.dart';

/// What FIDE reads of the open project's resolution, smarter than
/// `flutter pub outdated`: who holds each newer version back
/// ([PackageHolds]), and what each Upgrade and Override takes with it
/// ([PackageCascade]), so one click moves every package that must move.
@immutable
class PackageResolution {
  /// Creates the resolution of [holds], [upgrades] and [overrides].
  const PackageResolution({
    this.holds = PackageHolds.none,
    this.upgrades = const {},
    this.overrides = const {},
  });

  /// Reads [report] against the project's [pubspec] and the
  /// `dependency_overrides` pub reads ([pubspecOverrides]), the manifest
  /// of each package resolved ([locked], by name), of each release
  /// ([release]) and the SDKs installed ([sdks], by `environment:` key).
  factory PackageResolution.of(
    PubOutdated report, {
    required Pubspec pubspec,
    Pubspec? pubspecOverrides,
    Map<String, PackageManifest> locked = const {},
    ReleaseLookup? release,
    Map<String, String> sdks = const {},
  }) {
    final releaseOf = release ?? (_, _) => null;
    final held = report.latestHeldBack;
    final holds = PackageHolds.of(
      held,
      pubspec: pubspec,
      pubspecOverrides: pubspecOverrides,
      locked: locked,
      latest: {
        for (final package in held)
          package.name: ?releaseOf(package.name, '${package.latest}'),
      },
      sdks: sdks,
    );
    final byName = report.byName;
    final overridden = holds.overrides.keys.toSet();
    return PackageResolution(
      holds: holds,
      upgrades: {
        for (final package in report.upgradable)
          if (PackageCascade.ofUpgrade(
                package,
                report: byName,
                pubspec: pubspec,
                locked: locked,
                release: releaseOf,
                overridden: overridden,
              )
              case final cascade when !cascade.isEmpty)
            package.name: cascade,
      },
      overrides: {
        for (final package in report.declared)
          if (holds.canOverride(package))
            if (PackageCascade.ofOverride(
                  package,
                  report: byName,
                  locked: locked,
                  release: releaseOf,
                  overridden: overridden,
                )
                case final cascade when !cascade.isEmpty)
              package.name: cascade,
      },
    );
  }

  /// Nothing read: no hold, override nor cascade.
  static const PackageResolution none = PackageResolution();

  /// Who holds each newer version back, and the overrides pub reads.
  final PackageHolds holds;

  /// What upgrading each package takes, by name; one taking nothing left
  /// out.
  final Map<String, PackageCascade> upgrades;

  /// What overriding each package takes, by name; one taking nothing left
  /// out.
  final Map<String, PackageCascade> overrides;

  /// What upgrading the package [name] takes.
  PackageCascade upgradeOf(String name) =>
      upgrades[name] ?? PackageCascade.none;

  /// What overriding the package [name] takes.
  PackageCascade overrideOf(String name) =>
      overrides[name] ?? PackageCascade.none;

  @override
  bool operator ==(Object other) =>
      other is PackageResolution &&
      other.holds == holds &&
      mapEquals(other.upgrades, upgrades) &&
      mapEquals(other.overrides, overrides);

  @override
  int get hashCode => Object.hash(
    holds,
    Object.hashAllUnordered(upgrades.keys),
    Object.hashAllUnordered(overrides.keys),
  );
}
