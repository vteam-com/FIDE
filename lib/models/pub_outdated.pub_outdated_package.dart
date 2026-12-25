part of 'pub_outdated.dart';

/// One package of a [PubOutdated] report.
class PubOutdatedPackage {
  /// The package name.
  final String name;

  /// How the project depends on it: [directKind], [devKind] or transitive.
  final String kind;

  /// The version currently resolved; null when none is.
  final String? current;

  /// The newest version the current constraint allows; null when none
  /// does.
  final String? upgradable;

  /// The newest version resolvable with the other dependencies; null when
  /// pub found none.
  final String? resolvable;

  /// The newest published version; null when pub doesn't know it.
  final String? latest;

  /// Whether its authors discontinued the package.
  final bool isDiscontinued;

  /// The package its authors name in its place, when discontinued; null
  /// when they name none.
  final String? replacedBy;

  /// Whether the [current] version was retracted by its authors.
  final bool isCurrentRetracted;

  /// Whether a security advisory affects the [current] version.
  final bool isCurrentAffectedByAdvisory;

  /// Creates a package row.
  const PubOutdatedPackage({
    required this.name,
    required this.kind,
    this.current,
    this.upgradable,
    this.resolvable,
    this.latest,
    this.isDiscontinued = false,
    this.replacedBy,
    this.isCurrentRetracted = false,
    this.isCurrentAffectedByAdvisory = false,
  });

  /// Kind of a dependency declared under `dependencies`.
  static const String directKind = 'direct';

  /// Kind of a dependency declared under `dev_dependencies`.
  static const String devKind = 'dev';

  /// JSON keys of a package row.
  static const String _nameKey = 'package';
  static const String _kindKey = 'kind';
  static const String _currentKey = 'current';
  static const String _upgradableKey = 'upgradable';
  static const String _resolvableKey = 'resolvable';
  static const String _latestKey = 'latest';
  static const String _versionKey = 'version';
  static const String _discontinuedKey = 'isDiscontinued';
  static const String _replacedByKey = 'replacedBy';
  static const String _retractedKey = 'isCurrentRetracted';
  static const String _advisoryKey = 'isCurrentAffectedByAdvisory';

  /// Reads a row of `flutter pub outdated --json`; null when it has no
  /// package name.
  static PubOutdatedPackage? fromJson(Map<String, dynamic> json) {
    final name = json[_nameKey];
    if (name is! String) return null;
    return PubOutdatedPackage(
      name: name,
      kind: json[_kindKey]?.toString() ?? '',
      current: _versionOf(json[_currentKey]),
      upgradable: _versionOf(json[_upgradableKey]),
      resolvable: _versionOf(json[_resolvableKey]),
      latest: _versionOf(json[_latestKey]),
      isDiscontinued: json[_discontinuedKey] == true,
      replacedBy: json[_replacedByKey]?.toString(),
      isCurrentRetracted: json[_retractedKey] == true,
      isCurrentAffectedByAdvisory: json[_advisoryKey] == true,
    );
  }

  /// The version in a `{"version": ...}` [entry]; null when it is missing
  /// or empty.
  static String? _versionOf(dynamic entry) {
    if (entry is! Map<String, dynamic>) return null;
    final version = entry[_versionKey]?.toString();
    return version == null || version.isEmpty ? null : version;
  }

  /// Whether the project declares the package itself, as a direct or dev
  /// dependency.
  bool get isDeclared => kind == directKind || kind == devKind;

  /// Whether the project declares the package under `dev_dependencies`,
  /// used only to develop it, not shipped in the app.
  bool get isDev => kind == devKind;

  /// The pubspec section the package is declared in, by its [kind].
  String get pubspecSection =>
      isDev ? Pubspec.devDependenciesKey : Pubspec.dependenciesKey;

  /// Whether a resolvable version newer than the current one exists, so
  /// raising the constraint to [resolvable] upgrades the package.
  bool get canUpgrade => SemanticVersion.isNewer(resolvable, current);

  /// Whether the project declares the package and a version newer than
  /// the current one is published, whether or not it resolves.
  bool get hasUpdate => isDeclared && SemanticVersion.isNewer(latest, current);

  /// Whether [latest] may not be compatible with the other dependencies,
  /// as `flutter pub outdated` puts it: it is newer than the newest
  /// version that resolves with them.
  bool get isLatestIncompatible =>
      SemanticVersion.isNewer(latest, resolvable ?? current);

  /// Whether the project declares the package and its latest version is
  /// out but held back: something keeps it from resolving.
  bool get isLatestHeldBack => hasUpdate && isLatestIncompatible;

  /// The version the package can move to: [resolvable] when it upgrades,
  /// else [latest] when the project declares it and a newer one is out;
  /// null when there is none.
  String? get target => canUpgrade ? resolvable : (hasUpdate ? latest : null);

  /// Its versions as a row tells them: `4.7.1 → 4.8.0` toward [target],
  /// [current] alone without one, empty when none is resolved.
  String get versions => versionMove(current, target);

  /// The move [from] a version [to] another as rows tell it:
  /// `4.7.1 → 4.8.0`, [from] alone without [to], empty without [from].
  static String versionMove(String? from, String? to) => switch ((from, to)) {
    (final from?, final to?) => '$from → $to',
    (final from?, null) => from,
    _ => '',
  };

  /// Whether upgrading to [resolvable] crosses a breaking version, as
  /// semantic versioning marks it: the next major version, or the next
  /// minor one before 1.0.0.
  bool get isBreaking => SemanticVersion.isBreaking(current, resolvable);

  /// Whether the package needs the user's attention whatever its version:
  /// discontinued, or its current version retracted or under a security
  /// advisory.
  bool get needsAttention =>
      isDiscontinued || isCurrentRetracted || isCurrentAffectedByAdvisory;

  /// Why the package needs attention, one reason per line; empty when it
  /// doesn't.
  List<String> get warnings => [
    if (isCurrentAffectedByAdvisory)
      PackageStrings.aSecurityAdvisoryAffectsNameCurrent(name, current),
    if (isCurrentRetracted)
      PackageStrings.nameCurrentWasRetractedByIts(name, current),
    if (isDiscontinued)
      replacedBy == null
          ? PackageStrings.nameIsDiscontinued(name)
          : PackageStrings.discontinuedReplacedBy(name, replacedBy),
  ];
}
