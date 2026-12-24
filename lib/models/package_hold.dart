import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/pubspec.dart';

part 'package_hold.hold_kind.dart';

/// One reason a package's latest version doesn't resolve for the project:
/// who holds the package back and what it accepts, read from the pubspecs
/// pub resolved, where `flutter pub outdated` only says the latest may
/// not be mutually compatible.
class PackageHold {
  /// Creates a hold of [kind] by [holder] at [version], accepting
  /// [accepts], through the dependency [through] of the latest version,
  /// which [needs] it.
  const PackageHold(
    this.kind, {
    required this.holder,
    required this.accepts,
    this.version,
    this.through,
    this.needs,
  });

  /// What holds the package back.
  final HoldKind kind;

  /// Who holds it back: a package (`file_picker`, `flutter`), the file
  /// pinning it (`pubspec.yaml`) or the SDK (`Dart`).
  final String holder;

  /// The version of the package holding it back; null for another
  /// [kind], or a package of the Flutter SDK, versioned with it.
  final String? version;

  /// What [holder] accepts: a constraint (`^0.3.5+4`, `0.13.0`), or the
  /// version of the SDK installed.
  final String accepts;

  /// The dependency of the latest version through which the package is
  /// held, whose version [holder] constrains; null when [holder] holds the
  /// package itself.
  final String? through;

  /// What the latest version needs of [through] or of the SDK (`^0.4.0`,
  /// `^3.15.0`); null when [holder] holds the package itself.
  final String? needs;

  /// Who holds the package back, as its row names it: the package, the
  /// Flutter SDK, the overrides, the pubspec or the SDK installed.
  String get by => switch (kind) {
    HoldKind.package || HoldKind.project => holder,
    HoldKind.flutterSdk => AppStrings.flutterSdk,
    HoldKind.override => Pubspec.dependencyOverridesKey,
    HoldKind.sdk => '$holder $accepts',
  };

  /// The reason, told of the package [name] whose [latest] version it
  /// holds back.
  String text(String name, String latest) {
    final holding = switch (kind) {
      HoldKind.flutterSdk => '$holder (${AppStrings.flutterSdk})',
      HoldKind.override => PackageStrings.overridesIn(holder),
      _ => version == null ? holder : '$holder $version',
    };
    return switch ((kind, through)) {
      (HoldKind.sdk, _) => PackageStrings.latestNeedsSdk(
        '$name $latest',
        '$holder $needs',
        '$holder $accepts',
      ),
      (_, final through?) => PackageStrings.latestNeedsHeldDependency(
        '$name $latest',
        '$through $needs',
        holding,
        accepts,
      ),
      (HoldKind.project, null) => PackageStrings.fileAsksFor(holder, accepts),
      (HoldKind.override, null) => PackageStrings.holderPins(holding, accepts),
      (_, null) => PackageStrings.holderNeeds(holding, '$name $accepts'),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is PackageHold &&
      other.kind == kind &&
      other.holder == holder &&
      other.version == version &&
      other.accepts == accepts &&
      other.through == through &&
      other.needs == needs;

  @override
  int get hashCode =>
      Object.hash(kind, holder, version, accepts, through, needs);
}
