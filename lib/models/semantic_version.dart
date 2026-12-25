import 'package:pub_semver/pub_semver.dart';

/// Reads semantic versions and constraints, as pub writes them.
class SemanticVersion {
  /// Not instantiated: a namespace for [tryParse], [constraintOf],
  /// [lowerBound] and [isBreaking].
  const SemanticVersion._();

  /// [text] as a semantic version; null when it is none or isn't one,
  /// such as a git or path package's version.
  static Version? tryParse(String? text) {
    if (text == null) return null;
    try {
      return Version.parse(text);
    } on FormatException {
      return null;
    }
  }

  /// [text] as a version constraint, such as `^1.2.0`, `>=1.0.0 <2.0.0`
  /// or `1.2.3`; null when it is none or isn't one.
  static VersionConstraint? constraintOf(String? text) {
    if (text == null) return null;
    try {
      return VersionConstraint.parse(text);
    } on FormatException {
      return null;
    }
  }

  /// The lowest version [constraint] allows, such as `3.4.0` for `^3.4.0`
  /// or `>=3.4.0 <4.0.0`; null when it sets none or isn't a constraint.
  static Version? lowerBound(String? constraint) {
    final range = constraintOf(constraint);
    return range is VersionRange ? range.min : null;
  }

  /// Whether [version] is newer than [than]; false when either isn't a
  /// version.
  static bool isNewer(String? version, String? than) {
    final newer = tryParse(version);
    final older = tryParse(than);
    return newer != null && older != null && newer > older;
  }

  /// Whether moving from the version [from] to [to] crosses a breaking
  /// version, as semantic versioning marks it: the next major version, or
  /// the next minor one before 1.0.0; false when either isn't a version.
  static bool isBreaking(String? from, String? to) {
    final older = tryParse(from);
    final newer = tryParse(to);
    return older != null && newer != null && newer >= older.nextBreaking;
  }
}
