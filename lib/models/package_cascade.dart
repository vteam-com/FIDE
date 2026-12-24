import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/package_manifest.dart';
import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/models/semantic_version.dart';
import 'package:flutter/foundation.dart';
import 'package:pub_semver/pub_semver.dart';

part 'package_cascade.cascade_finder.dart';
part 'package_cascade.package_move.dart';

/// The pubspec of a package's release, given its name and version; null
/// when it can't be read, such as one missing from pub's cache.
typedef ReleaseLookup = PackageManifest? Function(String name, String version);

/// The packages that must move with one for its new version to resolve,
/// so a single Upgrade or Override moves them all, rather than the user
/// chasing each conflict pub reports in turn: a project pinning exact
/// versions has its pins outgrown by a new release needing newer ones,
/// as a package such as fPaint needing newer `archive`, `http` and
/// `image` than its app pins.
@immutable
class PackageCascade {
  /// Creates the cascade of [moves], [isComplete] when every package
  /// moving was followed.
  const PackageCascade({this.moves = const [], this.isComplete = true});

  /// What upgrading [package] to its resolvable version takes: each
  /// release moving in needing another version of a package than the one
  /// resolved, and each package resolved needing the old version of one
  /// moving, moves to its resolvable version, as `flutter pub outdated`
  /// found them all resolve together; listed, the declared packages whose
  /// constraint in [pubspec] keeps them from it, which pubspec.yaml must
  /// raise with [package]. Packages [overridden] never move, pub taking
  /// their override whatever the others need.
  factory PackageCascade.ofUpgrade(
    PubOutdatedPackage package, {
    required Map<String, PubOutdatedPackage> report,
    required Pubspec pubspec,
    required ReleaseLookup release,
    Map<String, PackageManifest> locked = const {},
    Set<String> overridden = const {},
  }) {
    bool pinned(String name, String to) {
      final constraint = SemanticVersion.constraintOf(
        PackageManifest.constraintOf(
          pubspec.dependencies[name] ?? pubspec.devDependencies[name],
        ),
      );
      final version = SemanticVersion.tryParse(to);
      return constraint != null &&
          version != null &&
          !constraint.allows(version);
    }

    return _CascadeFinder(
      report: report,
      locked: locked,
      release: release,
      overridden: overridden,
      isForcing: false,
    ).follow(package, '${package.resolvable}', listing: pinned);
  }

  /// What overriding [package] with its latest version takes: each
  /// release moving in needing another version of a package than the one
  /// resolved forces that package's latest too, whatever the others
  /// accept; listed, every package forced with it.
  factory PackageCascade.ofOverride(
    PubOutdatedPackage package, {
    required Map<String, PubOutdatedPackage> report,
    required ReleaseLookup release,
    Map<String, PackageManifest> locked = const {},
    Set<String> overridden = const {},
  }) => _CascadeFinder(
    report: report,
    locked: locked,
    release: release,
    overridden: overridden,
    isForcing: true,
  ).follow(package, '${package.latest}', listing: (_, _) => true);

  /// Nothing moves with the package.
  static const PackageCascade none = PackageCascade();

  /// The packages moving with the package, each to its new version: those
  /// pubspec.yaml or `dependency_overrides` must change.
  final List<PackageMove> moves;

  /// Whether every package moving was followed: false when a release's
  /// pubspec wasn't in pub's cache, or a package had no version to move
  /// to, so pub may still name another.
  final bool isComplete;

  /// Whether there is nothing to tell: nothing else moves, and that is
  /// sure.
  bool get isEmpty => moves.isEmpty && isComplete;

  /// [version], the package's, with the packages moving with it, as an
  /// action names what it moves: `2.3.3 and the 7 packages it needs`.
  String withMoves(String version) => moves.isEmpty
      ? version
      : PackageStrings.versionAndItsNeeds(
          version,
          moves.length.count(AppStrings.packageNoun),
        );

  /// The packages moving with the package.
  List<PubOutdatedPackage> get packages => [
    for (final move in moves) move.package,
  ];

  @override
  bool operator ==(Object other) =>
      other is PackageCascade &&
      other.isComplete == isComplete &&
      listEquals(other.moves, moves);

  @override
  int get hashCode => Object.hash(isComplete, Object.hashAll(moves));
}
