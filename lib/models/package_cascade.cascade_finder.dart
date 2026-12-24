part of 'package_cascade.dart';

/// Follows what a package moving to a new version takes: the versions its
/// new release needs of the others, and, when upgrading, the packages
/// needing the old version of one moving, each moving in turn.
class _CascadeFinder {
  const _CascadeFinder({
    required this.report,
    required this.locked,
    required this.release,
    required this.overridden,
    required this.isForcing,
  });

  /// Every package pub reported, by name: its current, resolvable and
  /// latest versions.
  final Map<String, PubOutdatedPackage> report;

  /// The manifest of each package resolved, by name.
  final Map<String, PackageManifest> locked;

  /// The manifest of a release, by name and version.
  final ReleaseLookup release;

  /// The packages `dependency_overrides` forces, which never move for
  /// another's need.
  final Set<String> overridden;

  /// Whether packages move by override, to their latest versions, the
  /// others' needs ignored; else by upgrade, to their resolvable ones,
  /// moving the packages needing their old versions too.
  final bool isForcing;

  /// The cascade of [package] moving to [version], listing the packages
  /// moving with it that [listing] tells, given each name and the version
  /// it moves to.
  PackageCascade follow(
    PubOutdatedPackage package,
    String version, {
    required bool Function(String name, String to) listing,
  }) {
    final moved = {package.name: version};
    final pending = [package.name];
    var isComplete = true;
    void move(String name, {VersionConstraint? needed}) {
      final to = _targetOf(name, needed);
      if (to == null) {
        isComplete = false;
        return;
      }
      moved[name] = to;
      pending.add(name);
    }

    while (pending.isNotEmpty) {
      final mover = pending.removeLast();
      final to = moved[mover]!;
      final manifest = _manifestOf(mover, to);
      if (manifest == null) {
        isComplete = false;
      } else {
        for (final (dependency, needed) in _needs(manifest)) {
          if (moved[dependency] case final target?) {
            final version = SemanticVersion.tryParse(target);
            if (version == null || !needed.allows(version)) isComplete = false;
          } else if (!_fits(dependency, needed)) {
            move(dependency, needed: needed);
          }
        }
      }
      if (!isForcing) {
        for (final holder in _holdersOf(mover, to, moved)) {
          move(holder);
        }
      }
    }
    return PackageCascade(
      moves: [
        for (final MapEntry(key: name, value: to) in moved.entries)
          if (name != package.name && listing(name, to))
            if (report[name] case final moving?) PackageMove(moving, to),
      ],
      isComplete: isComplete,
    );
  }

  /// The constraint [manifest] puts on each dependency pub resolves by
  /// version, but those `dependency_overrides` forces.
  Iterable<(String, VersionConstraint)> _needs(PackageManifest manifest) sync* {
    for (final MapEntry(key: dependency, value: constraint)
        in manifest.dependencies.entries) {
      if (overridden.contains(dependency)) continue;
      if (SemanticVersion.constraintOf(constraint) case final needed?) {
        yield (dependency, needed);
      }
    }
  }

  /// Whether the version of [name] resolved now is one [needed] allows,
  /// or [name] isn't resolved, pub adding it.
  bool _fits(String name, VersionConstraint needed) {
    final current = SemanticVersion.tryParse(report[name]?.current);
    return current == null || needed.allows(current);
  }

  /// The packages resolved, neither moving nor forced, whose constraint on
  /// [mover] excludes the version it moves [to].
  Iterable<String> _holdersOf(
    String mover,
    String to,
    Map<String, String> moved,
  ) sync* {
    final version = SemanticVersion.tryParse(to);
    if (version == null) return;
    for (final holder in locked.values) {
      if (moved.containsKey(holder.name) || overridden.contains(holder.name)) {
        continue;
      }
      final accepted = SemanticVersion.constraintOf(holder.dependencies[mover]);
      if (accepted != null && !accepted.allows(version)) yield holder.name;
    }
  }

  /// The version [name] moves to, newer than the one resolved and one
  /// [needed] allows, when given: its latest when forcing, else its
  /// resolvable one; null when it has none.
  String? _targetOf(String name, VersionConstraint? needed) {
    final package = report[name];
    final target = isForcing ? package?.latest : package?.resolvable;
    final current = SemanticVersion.tryParse(package?.current);
    final version = SemanticVersion.tryParse(target);
    if (current == null || version == null || version <= current) return null;
    return needed == null || needed.allows(version) ? target : null;
  }

  /// The manifest of [name] at [version]: the one resolved, when it stays
  /// at it, else the release's.
  PackageManifest? _manifestOf(String name, String version) =>
      version == report[name]?.current ? locked[name] : release(name, version);
}
