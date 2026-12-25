import 'package:fide/models/yaml_map.dart';
import 'package:yaml/yaml.dart';

/// The parts of a `pubspec.yaml` the IDE reads.
class Pubspec {
  /// Key of the commands a package lets `dart run` start.
  static const String executablesKey = 'executables';

  /// Key of the `flutter:` section declaring a plugin.
  static const String pluginKey = 'plugin';

  /// Key of a plugin's section naming the plugin it implements, in a
  /// federated plugin's platform package.
  static const String implementsKey = 'implements';

  /// Keys of the `flutter:` section bundling files with the app.
  static const List<String> bundledKeys = ['assets', 'fonts'];

  /// Key of the package description.
  static const String descriptionKey = 'description';

  /// Key of the direct dependencies section.
  static const String dependenciesKey = 'dependencies';

  /// Key of the dev dependencies section.
  static const String devDependenciesKey = 'dev_dependencies';

  /// Key of the section forcing a package's version, whatever the other
  /// packages accept.
  static const String dependencyOverridesKey = 'dependency_overrides';

  /// Name of the file whose [dependencyOverridesKey], when it has one,
  /// pub reads in place of the pubspec's, often kept out of Git.
  static const String overridesFileName = 'pubspec_overrides.yaml';

  /// Name of the package manifest file.
  static const String fileName = 'pubspec.yaml';

  /// Name of the file pub writes the versions it resolved in.
  static const String lockFileName = 'pubspec.lock';

  /// Key of the `flutter:` section, and the name of the Flutter SDK a
  /// dependency comes from (`sdk: flutter`).
  static const String flutterKey = 'flutter';

  /// Key of `flutter: generate:`, which turns on generated localizations.
  static const String generateKey = 'generate';

  /// Key of the `environment:` section, the SDK constraints.
  static const String environmentKey = 'environment';

  /// Key of the SDK a dependency comes from, and of the Dart SDK's
  /// constraint in `environment:`.
  static const String sdkKey = 'sdk';

  /// Key of the package version.
  static const String versionKey = 'version';

  /// Key of the package's name.
  static const String nameKey = 'name';

  /// Key telling where the package is published.
  static const String publishToKey = 'publish_to';

  /// [publishToKey]'s value of an app, published nowhere.
  static const String notPublished = 'none';

  /// The `flutter: config:` key turning Swift Package Manager on or off.
  static const String _swiftPackageManagerKey = 'enable-swift-package-manager';

  /// Package name.
  final String? name;

  /// Package version.
  final String? version;

  /// [version] as shown beside the project's name (`v1.2.0+3`), null
  /// when the pubspec has none.
  String? get versionLabel => versionLabelOf(version);

  /// Package description.
  final String? description;

  /// The `dependencies:` section; empty when absent.
  final Map<String, Object?> dependencies;

  /// The `dev_dependencies:` section; empty when absent.
  final Map<String, Object?> devDependencies;

  /// The `dependency_overrides:` section; empty when absent.
  final Map<String, Object?> dependencyOverrides;

  /// The entry declaring the package [name], as a dependency or a dev
  /// dependency: a constraint, or a map giving its source; null when the
  /// pubspec declares it in neither section.
  Object? declared(String name) => dependencies[name] ?? devDependencies[name];

  /// Whether the file has a `dependency_overrides:` key, even an empty
  /// one, which in [overridesFileName] replaces the pubspec's.
  final bool hasDependencyOverrides;

  /// The top-level `flutter:` section; empty when absent or empty.
  final Map<String, Object?> flutterSection;

  /// Whether the file has a top-level `flutter:` key, even an empty one.
  final bool hasFlutterSection;

  /// The `flutter_launcher_icons:` section; empty when absent.
  final Map<String, Object?> launcherIconsSection;

  /// The 1-based line declaring each direct and dev dependency.
  final Map<String, int> dependencyLines;

  /// The SDK constraints of `environment:`, by key (`sdk` for Dart,
  /// `flutter`); empty when unset.
  final Map<String, Object?> environment;

  /// The 1-based line of each SDK constraint of `environment:`, by key.
  final Map<String, int> environmentLines;

  /// The 1-based line of the `environment:` key; null when absent.
  final int? environmentLine;

  /// Where the package is published (`publish_to:`); null when unset, as
  /// for a package published on pub.dev.
  final String? publishTo;

  /// The 1-based line of `flutter: config: enable-swift-package-manager`;
  /// null when the project doesn't set it.
  final int? swiftPackageManagerLine;

  const Pubspec._({
    required this.name,
    required this.version,
    required this.description,
    required this.dependencies,
    required this.devDependencies,
    required this.dependencyOverrides,
    required this.hasDependencyOverrides,
    required this.flutterSection,
    required this.hasFlutterSection,
    required this.launcherIconsSection,
    required this.dependencyLines,
    required this.environment,
    required this.environmentLines,
    required this.environmentLine,
    required this.publishTo,
    required this.swiftPackageManagerLine,
    required this.hasExecutables,
  });

  /// [version] as shown beside a project's name (`v1.2.0+3`); null for
  /// none.
  static String? versionLabelOf(String? version) =>
      version == null ? null : 'v$version';

  /// Parses pubspec [content]; content that isn't a YAML map yields an
  /// empty pubspec.
  factory Pubspec.parse(String content) {
    final map = yamlMapOf(content) ?? YamlMap();
    return Pubspec._(
      name: map[nameKey]?.toString(),
      version: map[versionKey]?.toString(),
      description: map[descriptionKey]?.toString(),
      dependencies: _section(map[dependenciesKey]),
      devDependencies: _section(map[devDependenciesKey]),
      dependencyOverrides: _section(map[dependencyOverridesKey]),
      hasDependencyOverrides: map.containsKey(dependencyOverridesKey),
      flutterSection: _section(map[flutterKey]),
      hasFlutterSection: map.containsKey(flutterKey),
      launcherIconsSection: _section(map['flutter_launcher_icons']),
      dependencyLines: {
        ..._keyLines(map.nodes[dependenciesKey]),
        ..._keyLines(map.nodes[devDependenciesKey]),
      },
      environment: _section(map[environmentKey]),
      environmentLines: _keyLines(map.nodes[environmentKey]),
      environmentLine: _keyLines(map)[environmentKey],
      publishTo: map[publishToKey]?.toString(),
      swiftPackageManagerLine: _keyLines(
        map.nodes[flutterKey] is YamlMap
            ? (map.nodes[flutterKey]! as YamlMap).nodes['config']
            : null,
      )[_swiftPackageManagerKey],
      hasExecutables: map.containsKey(executablesKey),
    );
  }

  /// Whether this is a Flutter package: it depends on the Flutter SDK or
  /// has a `flutter:` section.
  bool get isFlutter =>
      hasFlutterSection || isFlutterSdk(dependencies[flutterKey]);

  /// Whether this is an app, published nowhere (`publish_to: none`).
  bool get isApp => publishTo == notPublished;

  /// Whether `flutter: generate: true` is set.
  bool get generatesLocalizations => flutterSection[generateKey] == true;

  /// Whether the dependency [value] comes from the Flutter SDK
  /// (`sdk: flutter`).
  static bool isFlutterSdk(Object? value) =>
      value is Map && value[sdkKey] == flutterKey;

  /// Project-relative image paths `flutter_launcher_icons:` generates
  /// icons from: its own `image_path`, then each platform's.
  List<String> get launcherIconsImagePaths => [
    for (final section in [
      launcherIconsSection,
      for (final value in launcherIconsSection.values) _section(value),
    ])
      if (section['image_path'] case final String path) path,
  ];

  /// Whether `flutter: config: enable-swift-package-manager: false` keeps
  /// the project on CocoaPods.
  bool get disablesSwiftPackageManager =>
      _section(flutterSection['config'])[_swiftPackageManagerKey] == false;

  /// Whether the package declares commands `dart run` starts.
  final bool hasExecutables;

  /// Whether the package is a Flutter plugin, with native code.
  bool get isPlugin => flutterSection.containsKey(pluginKey);

  /// Whether the package implements a federated plugin for a platform,
  /// which the plugin it implements brings in, never imported.
  bool get implementsPlugin =>
      _section(flutterSection[pluginKey]).containsKey(implementsKey);

  /// Whether the package bundles assets or fonts with the app, used by
  /// path rather than imported.
  bool get bundlesFiles => bundledKeys.any(flutterSection.containsKey);

  /// Whether [package] is a direct dependency.
  bool dependsOn(String package) => dependencies.containsKey(package);

  /// The 1-based line of each key of [node], a YAML map; empty when it
  /// isn't one.
  static Map<String, int> _keyLines(YamlNode? node) {
    if (node is! YamlMap) return const {};
    return {
      for (final key in node.nodes.keys)
        if (key is YamlNode) '${key.value}': key.span.start.line + 1,
    };
  }

  /// [value] as a string-keyed map, or empty when it isn't a map.
  static Map<String, Object?> _section(Object? value) {
    if (value is! Map) return const {};
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
}
