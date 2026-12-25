import 'package:fide/models/package_manifest.dart';

/// A package's version listing, as pub.dev's API serves it at
/// `/api/packages/<name>` and pub keeps it in its cache: each published
/// version with its pubspec and release date.
abstract final class PubListing {
  /// JSON key of the listing's releases.
  static const String _versionsKey = 'versions';

  /// JSON key of a release's version.
  static const String _versionKey = 'version';

  /// JSON key of a release's pubspec, as a JSON object.
  static const String pubspecKey = 'pubspec';

  /// JSON key of a release's date.
  static const String publishedKey = 'published';

  /// The releases [listing] holds, as pub.dev lists them; empty when it is
  /// null or holds none.
  static List<Map<String, dynamic>> releases(Map<String, dynamic>? listing) => [
    for (final release in listing?[_versionsKey] as List? ?? const [])
      if (release is Map<String, dynamic>) release,
  ];

  /// The release of [version] in [listing]; null when it lists none.
  static Map<String, dynamic>? release(
    Map<String, dynamic>? listing,
    String? version,
  ) =>
      releases(listing)
          .where((release) => release[_versionKey] == version)
          .firstOrNull;

  /// What the [release] of [version] in [listing] asks of the other
  /// packages and the SDKs, as its pubspec says; null when it lists no
  /// such release, or no pubspec for it.
  static PackageManifest? manifestOf(
    Map<String, dynamic>? listing,
    String? version,
  ) => switch (release(listing, version)?[pubspecKey]) {
    final Map<Object?, Object?> pubspec => PackageManifest.of(pubspec),
    _ => null,
  };
}
