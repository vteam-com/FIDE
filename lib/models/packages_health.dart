import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/package_health.dart';
import 'package:fide/models/semantic_version.dart';
import 'package:pub_semver/pub_semver.dart';

/// An SDK as a project's pubspec.yaml and its packages constrain it: the
/// oldest version of [name] pubspec.yaml [allowed] (null when unset), and
/// the oldest its packages accept, [needed] by one of them (null when none
/// constrains it).
typedef SdkNeed = ({
  String name,
  Version? allowed,
  ({Version version, String package})? needed,
});

/// The health of a project's declared pub.dev packages: each package's,
/// the weak ones, and the SDK versions they need, beside those the
/// project's pubspec.yaml requires.
class PackagesHealth {
  /// Creates the health of [packages], in pub's order, in a project whose
  /// pubspec.yaml constrains Dart to [dartDeclared] and Flutter to
  /// [flutterDeclared].
  PackagesHealth(this.packages, {this.dartDeclared, this.flutterDeclared})
    : _byName = {for (final health in packages) health.name: health};

  /// The Dart SDK constraint of the project's pubspec.yaml, such as
  /// `>=3.14.0`; null when unset.
  final String? dartDeclared;

  /// The Flutter SDK constraint of the project's pubspec.yaml; null when
  /// unset, as `flutter create` leaves it.
  final String? flutterDeclared;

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

  /// Each SDK the project or its packages constrain: its name, the oldest
  /// version pubspec.yaml allows (null when unset) and the oldest its
  /// packages accept with the package demanding it (null when none
  /// constrains it); Dart first.
  List<SdkNeed> get sdks => [
    for (final (name, declared, needed) in [
      (AppStrings.dart, dartDeclared, dartRequired),
      (PackageStrings.flutter, flutterDeclared, flutterRequired),
    ])
      if (SemanticVersion.lowerBound(declared) case final allowed
          when allowed != null || needed != null)
        (name: name, allowed: allowed, needed: needed),
  ];

  /// The highest lower bound of the packages' [constraint], and the
  /// package setting it; null when none sets one.
  ({Version version, String package})? _highest(
    String? Function(PackageHealth health) constraint,
  ) {
    ({Version version, String package})? highest;
    for (final health in packages) {
      final version = SemanticVersion.lowerBound(constraint(health));
      if (version != null && (highest == null || version > highest.version)) {
        highest = (version: version, package: health.name);
      }
    }
    return highest;
  }
}
