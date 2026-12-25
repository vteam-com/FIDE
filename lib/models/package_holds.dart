import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/package_hold.dart';
import 'package:fide/models/package_manifest.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pub_sdk.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/models/semantic_version.dart';
import 'package:flutter/foundation.dart';
import 'package:pub_semver/pub_semver.dart';

part 'package_holds.hold_finder.dart';

/// Why the open project's packages don't resolve to their latest
/// versions, where `flutter pub outdated` only says such a version may
/// not be mutually compatible: for each, who holds it back ([HoldKind]),
/// read offline from the pubspecs pub resolved; and the
/// `dependency_overrides` pub reads, pinning versions until removed.
@immutable
class PackageHolds {
  /// Creates the holds, by package name, and the [overrides] pub reads
  /// from [overridesFile].
  const PackageHolds({
    this.byPackage = const {},
    this.overrides = const {},
    this.overridesFile = Pubspec.fileName,
  });

  /// Finds who holds each of [packages] back from its latest version,
  /// whose pubspec [latest] gives by name when known: the overrides pub
  /// reads (from [pubspecOverrides], the project's `pubspec_overrides.yaml`,
  /// when it declares some, else from [pubspec]), the packages pub
  /// resolved, [locked] by name, whose constraints exclude it, the SDKs
  /// installed, [sdks] by `environment:` key, older than it needs, the
  /// packages keeping a dependency it needs at another version, then
  /// [pubspec]'s own constraint.
  factory PackageHolds.of(
    Iterable<PubOutdatedPackage> packages, {
    required Pubspec pubspec,
    Pubspec? pubspecOverrides,
    Map<String, PackageManifest> locked = const {},
    Map<String, PackageManifest> latest = const {},
    Map<String, String> sdks = const {},
  }) {
    final overridesFile = overridesFileOf(pubspecOverrides);
    final declaring = overridesFile == Pubspec.overridesFileName
        ? pubspecOverrides
        : pubspec;
    final overrides = {
      for (final MapEntry(:key, :value)
          in declaring?.dependencyOverrides.entries ??
              const <MapEntry<String, Object?>>[])
        key: PackageManifest.constraintOf(value),
    };
    final finder = _HoldFinder(
      pubspec: pubspec,
      overrides: overrides,
      overridesFile: overridesFile,
      locked: locked,
      sdks: sdks,
    );
    return PackageHolds(
      byPackage: {
        for (final package in packages)
          if (finder.holdsOf(package, latest[package.name]) case final holds
              when holds.isNotEmpty)
            package.name: holds,
      },
      overrides: overrides,
      overridesFile: overridesFile,
    );
  }

  /// No hold and no override, as before pub resolved anything.
  static const PackageHolds none = PackageHolds();

  /// The file whose `dependency_overrides` pub reads, given the project's
  /// `pubspec_overrides.yaml` [overrides], null when it has none: that
  /// file when it declares some, as pub then ignores the pubspec's, else
  /// pubspec.yaml.
  static String overridesFileOf(Pubspec? overrides) =>
      (overrides?.hasDependencyOverrides ?? false)
      ? Pubspec.overridesFileName
      : Pubspec.fileName;

  /// Who holds each package back, by name; a package held by nothing
  /// FIDE can tell left out.
  final Map<String, List<PackageHold>> byPackage;

  /// The versions `dependency_overrides` forces, by package: a
  /// constraint, null for a package taken from a path or Git.
  final Map<String, String?> overrides;

  /// The file pub reads [overrides] from, where Override writes.
  final String overridesFile;

  /// Who holds the package [name] back; empty when nothing FIDE can tell.
  List<PackageHold> of(String name) => byPackage[name] ?? const [];

  /// Why [package]'s latest version is held back, a line per hold;
  /// empty when FIDE can't tell.
  List<String> reasonsOf(PubOutdatedPackage package) => [
    for (final hold in of(package.name))
      hold.text(package.name, '${package.latest}'),
  ];

  /// Whether `dependency_overrides` forces the package [name].
  bool isOverridden(String name) => overrides.containsKey(name);

  /// Whether Override may force [package]'s latest version: held back, no
  /// older version to upgrade to first, and not overridden with a path or
  /// Git, the user's own choice.
  bool canOverride(PubOutdatedPackage package) =>
      package.isLatestHeldBack &&
      !package.canUpgrade &&
      (!overrides.containsKey(package.name) || overrides[package.name] != null);

  /// Who holds the package [name] back, as its row names them, each once
  /// (`file_picker, Flutter SDK`); null when FIDE can't tell. The
  /// project's own constraint is left out, as it holds nothing an upgrade
  /// doesn't move.
  String? heldBy(String name) {
    final by = {
      for (final hold in of(name))
        if (hold.kind != HoldKind.project) hold.by,
    };
    return by.isEmpty ? null : by.join(', ');
  }

  @override
  bool operator ==(Object other) =>
      other is PackageHolds &&
      other.overridesFile == overridesFile &&
      mapEquals(other.overrides, overrides) &&
      other.byPackage.length == byPackage.length &&
      byPackage.entries.every(
        (entry) => listEquals(other.byPackage[entry.key], entry.value),
      );

  @override
  int get hashCode => Object.hash(
    overridesFile,
    Object.hashAllUnordered(overrides.entries.map((e) => (e.key, e.value))),
    Object.hashAllUnordered(byPackage.keys),
  );
}
