part of 'package_holds.dart';

/// Finds who holds a package back from its latest version, from the
/// project's [pubspec], the [overrides] pub reads, the packages pub
/// resolved and the SDKs installed.
class _HoldFinder {
  const _HoldFinder({
    required this.pubspec,
    required this.overrides,
    required this.overridesFile,
    required this.locked,
    required this.sdks,
  });

  /// The project's pubspec.
  final Pubspec pubspec;

  /// The versions `dependency_overrides` forces, by package; null for a
  /// path or Git.
  final Map<String, String?> overrides;

  /// The file pub reads [overrides] from.
  final String overridesFile;

  /// The packages pub resolved, by name, the project left out.
  final Map<String, PackageManifest> locked;

  /// The versions of the SDKs installed, by `environment:` key.
  final Map<String, String> sdks;

  /// The SDKs a package's `environment:` constrains, by key, with their
  /// names.
  static const List<(String, String)> _sdkNames = [
    (Pubspec.sdkKey, AppStrings.dart),
    (Pubspec.flutterKey, PackageStrings.flutter),
  ];

  /// Who holds [package] back from its latest version, whose pubspec
  /// [manifest] gives when known: an override, the packages and SDKs,
  /// then the project's own constraint.
  List<PackageHold> holdsOf(
    PubOutdatedPackage package,
    PackageManifest? manifest,
  ) {
    final name = package.name;
    final latest = SemanticVersion.tryParse(package.latest);
    if (latest == null) return const [];
    final declared = PackageManifest.constraintOf(
      pubspec.dependencies[name] ?? pubspec.devDependencies[name],
    );
    return [
      ?_override(name, (forced) => !forced.allows(latest)),
      ..._holders(name, (accepted) => !accepted.allows(latest)),
      if (manifest != null) ...[
        ..._sdkHolds(manifest),
        ..._dependencyHolds(name, manifest),
      ],
      if (SemanticVersion.constraintOf(declared) case final own?
          when !own.allows(latest))
        PackageHold(
          HoldKind.project,
          holder: Pubspec.fileName,
          accepts: '$declared',
        ),
    ];
  }

  /// The override of [name] when [excludes] says it holds it back, one
  /// with a path or Git always; null when there is none.
  PackageHold? _override(
    String name,
    bool Function(VersionConstraint forced) excludes, {
    String? through,
    String? needs,
  }) {
    if (!overrides.containsKey(name)) return null;
    final forced = overrides[name];
    final constraint = SemanticVersion.constraintOf(forced);
    if (constraint != null && !excludes(constraint)) return null;
    return PackageHold(
      HoldKind.override,
      holder: overridesFile,
      accepts: forced ?? PackageStrings.anotherSource,
      through: through,
      needs: needs,
    );
  }

  /// The packages pub resolved whose constraint on [name] [excludes] says
  /// holds it back, through the dependency [through] of the latest
  /// version, which [needs] it, when given; the outermost alone
  /// ([_outermost]).
  List<PackageHold> _holders(
    String name,
    bool Function(VersionConstraint accepted) excludes, {
    String? through,
    String? needs,
  }) => _outermost([
    for (final holder in locked.values)
      if (holder.dependencies[name] case final accepted?)
        if (SemanticVersion.constraintOf(accepted) case final constraint?
            when excludes(constraint))
          PackageHold(
            holder.isSdk ? HoldKind.flutterSdk : HoldKind.package,
            holder: holder.name,
            version: holder.isSdk ? null : holder.version,
            accepts: accepted,
            through: through,
            needs: needs,
          ),
  ]);

  /// [holds] without those by a package another of them depends on, as
  /// a federated plugin's platform packages, its own package telling them
  /// once; all of them when each depends on another.
  List<PackageHold> _outermost(List<PackageHold> holds) {
    final holders = {for (final hold in holds) hold.holder};
    final outermost = [
      for (final hold in holds)
        if (!holders.any(
          (other) => other != hold.holder && _reaches(other, hold.holder),
        ))
          hold,
    ];
    return outermost.isEmpty ? holds : outermost;
  }

  /// Whether the package [from] depends on [to], directly or through
  /// others, as pub resolved them.
  bool _reaches(String from, String to) {
    final seen = {from};
    final pending = [from];
    while (pending.isNotEmpty) {
      for (final next
          in locked[pending.removeLast()]?.dependencies.keys ??
              const <String>[]) {
        if (next == to) return true;
        if (seen.add(next)) pending.add(next);
      }
    }
    return false;
  }

  /// The SDKs installed older than [manifest], the latest version, needs.
  Iterable<PackageHold> _sdkHolds(PackageManifest manifest) sync* {
    for (final (key, sdk) in _sdkNames) {
      final needed = manifest.environment[key];
      final installed = sdks[key];
      final constraint = SemanticVersion.constraintOf(needed);
      final version = SemanticVersion.tryParse(installed);
      if (installed == null || constraint == null || version == null) {
        continue;
      }
      if (constraint.allows(version)) continue;
      yield PackageHold(
        HoldKind.sdk,
        holder: sdk,
        accepts: installed,
        needs: needed,
      );
    }
  }

  /// The holds of [name] through the dependencies of its latest version,
  /// [manifest]: each needing another version than the one resolved,
  /// which a package other than [name] or an override keeps, accepting
  /// none it needs.
  Iterable<PackageHold> _dependencyHolds(
    String name,
    PackageManifest manifest,
  ) sync* {
    for (final MapEntry(key: dependency, value: needed)
        in manifest.dependencies.entries) {
      final needs = SemanticVersion.constraintOf(needed);
      final resolved = SemanticVersion.tryParse(locked[dependency]?.version);
      if (needs == null || resolved == null || needs.allows(resolved)) {
        continue;
      }
      bool clashes(VersionConstraint accepted) =>
          accepted.intersect(needs).isEmpty;
      yield* _holders(
        dependency,
        clashes,
        through: dependency,
        needs: needed,
      ).where((hold) => hold.holder != name);
      if (_override(dependency, clashes, through: dependency, needs: needed)
          case final hold?) {
        yield hold;
      }
    }
  }
}
