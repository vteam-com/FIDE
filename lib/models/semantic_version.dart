import 'package:pub_semver/pub_semver.dart';

/// Reads semantic versions and constraints, as pub writes them.
class SemanticVersion {
  /// Not instantiated: a namespace for [tryParse] and [lowerBound].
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

  /// The lowest version [constraint] allows, such as `3.4.0` for `^3.4.0`
  /// or `>=3.4.0 <4.0.0`; null when it sets none or isn't a constraint.
  static Version? lowerBound(String? constraint) {
    if (constraint == null) return null;
    try {
      final range = VersionConstraint.parse(constraint);
      return range is VersionRange ? range.min : null;
    } on FormatException {
      return null;
    }
  }
}
