import 'package:pub_semver/pub_semver.dart';

/// Reads semantic versions, as pub writes them.
class SemanticVersion {
  /// Not instantiated: a namespace for [tryParse].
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
}
