import 'package:fide/models/pubspec.dart';

/// What a version of a package asks of the others, as its pubspec says:
/// the version constraint on each of its dependencies and on the SDKs.
class PackageManifest {
  /// Creates the manifest of the package [name] at [version].
  const PackageManifest({
    required this.name,
    this.version,
    this.isSdk = false,
    this.dependencies = const {},
    this.environment = const {},
  });

  /// Reads [pubspec], a package's pubspec as a YAML or JSON map, such as
  /// the one in its folder or the one pub.dev lists for a release; [isSdk]
  /// when the package comes with the Flutter SDK. Its dev dependencies are
  /// left out, as pub resolves only the project's.
  factory PackageManifest.of(
    Map<Object?, Object?> pubspec, {
    bool isSdk = false,
  }) {
    final dependencies = pubspec[Pubspec.dependenciesKey];
    final environment = pubspec[Pubspec.environmentKey];
    return PackageManifest(
      name: '${pubspec[_nameKey]}',
      version: pubspec[Pubspec.versionKey]?.toString(),
      isSdk: isSdk,
      dependencies: {
        if (dependencies is Map)
          for (final MapEntry(:key, :value) in dependencies.entries)
            '$key': ?constraintOf(value),
      },
      environment: {
        if (environment is Map)
          for (final MapEntry(:key, :value) in environment.entries)
            if (value is String) '$key': value,
      },
    );
  }

  /// Key of a pubspec's package name.
  static const String _nameKey = 'name';

  /// Key of a hosted dependency's version constraint, when it is a map.
  static const String _versionConstraintKey = 'version';

  /// The package's name.
  final String name;

  /// The package's version; null when its pubspec names none, as the
  /// Flutter SDK's packages don't.
  final String? version;

  /// Whether the package comes with the Flutter SDK, as `flutter` and
  /// `flutter_test` do, pinning the versions of the packages they use.
  final bool isSdk;

  /// The version constraint on each dependency pub resolves by version,
  /// by name (`^1.2.0`, `0.13.0`, `any`); those from an SDK, a path or Git
  /// left out.
  final Map<String, String> dependencies;

  /// The SDK constraints, by `environment:` key ([Pubspec.sdkKey] for
  /// Dart, [Pubspec.flutterKey]).
  final Map<String, String> environment;

  /// The version constraint the pubspec dependency [value] sets: the
  /// string itself, or the `version` of a hosted dependency's map; null
  /// for one without a version, from an SDK, a path or Git, or with none
  /// set, which accepts any.
  static String? constraintOf(Object? value) => switch (value) {
    final String constraint => constraint,
    {_versionConstraintKey: final String constraint} => constraint,
    _ => null,
  };
}
