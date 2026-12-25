part of 'package_cascade.dart';

/// A package moving from its current version [to] another, with the one
/// whose cascade it is part of.
@immutable
class PackageMove {
  /// Creates the move of [package] [to] a version.
  const PackageMove(this.package, this.to);

  /// The package moving, as `flutter pub outdated` reports it.
  final PubOutdatedPackage package;

  /// The version it moves to.
  final String to;

  /// The move as a row tells it: `archive 4.7.1 → 4.8.0`.
  String get text =>
      '${package.name} ${PubOutdatedPackage.versionMove(package.current, to)}';

  /// Whether the move crosses a breaking version.
  bool get isBreaking => SemanticVersion.isBreaking(package.current, to);

  @override
  bool operator ==(Object other) =>
      other is PackageMove &&
      other.package.name == package.name &&
      other.package.current == package.current &&
      other.to == to;

  @override
  int get hashCode => Object.hash(package.name, package.current, to);
}
