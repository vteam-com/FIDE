import 'package:fide/models/package_health.dart';
import 'package:pub_semver/pub_semver.dart';

/// The health of a project's declared pub.dev packages: each package's,
/// the weak ones, and the SDK versions the project needs to build them.
class PackagesHealth {
  /// Creates the health of [packages], in pub's order.
  PackagesHealth(this.packages)
    : _byName = {for (final health in packages) health.name: health};

  /// Each package's health, in pub's order.
  final List<PackageHealth> packages;

  final Map<String, PackageHealth> _byName;

  /// The health of the package named [name]; null when unknown.
  PackageHealth? of(String name) => _byName[name];

  /// The weak packages, in pub's order.
  List<PackageHealth> get weak => [
    for (final health in packages)
      if (health.isWeak) health,
  ];

  /// The lowest Dart SDK the packages allow, and the package demanding
  /// it; null when none names one.
  ({Version version, String package})? get dartRequired =>
      _highest((health) => health.dartConstraint);

  /// The lowest Flutter SDK the packages allow, and the package demanding
  /// it; null when none names one.
  ({Version version, String package})? get flutterRequired =>
      _highest((health) => health.flutterConstraint);

  /// The highest lower bound of the packages' [constraint], and the
  /// package setting it; null when none sets one.
  ({Version version, String package})? _highest(
    String? Function(PackageHealth health) constraint,
  ) {
    ({Version version, String package})? highest;
    for (final health in packages) {
      final version = PackageHealth.lowerBound(constraint(health));
      if (version != null && (highest == null || version > highest.version)) {
        highest = (version: version, package: health.name);
      }
    }
    return highest;
  }
}
