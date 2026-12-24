import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pubspec.dart';
import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart';

/// Rewrites a pubspec's dependencies, raising constraints to newer
/// versions, overriding them or removing packages: text in, text out,
/// with no process or disk access.
abstract final class PubspecUpgrader {
  /// Raises the constraints of [packages] in [pubspecYaml] to their
  /// resolvable versions, keeping its formatting and comments; only the
  /// direct and dev dependencies with a newer resolvable version.
  ///
  /// Returns the new text and the packages raised; a package the pubspec
  /// doesn't declare where pub says it does is left alone.
  static ({String yaml, List<PubOutdatedPackage> upgraded}) upgrade(
    String pubspecYaml,
    Iterable<PubOutdatedPackage> packages,
  ) {
    final editor = YamlEditor(pubspecYaml);
    final upgraded = <PubOutdatedPackage>[];
    for (final package in packages) {
      if (!package.isDeclared || !package.canUpgrade) continue;
      final path = [package.pubspecSection, package.name];
      try {
        // Parse at the path to make sure it exists
        editor.parseAt(path);
        editor.update(path, package.resolvable);
        upgraded.add(package);
      } on ArgumentError {
        // Not declared where pub says: skip it
      }
    }
    return (yaml: editor.toString(), upgraded: upgraded);
  }

  /// [yaml], a pubspec or its `pubspec_overrides.yaml`, forcing each
  /// package of [versions] to its version in its `dependency_overrides`,
  /// the section added when missing, keeping its formatting and comments.
  static String withOverrides(String yaml, Map<String, String> versions) {
    final editor = YamlEditor(yaml);
    const section = [Pubspec.dependencyOverridesKey];
    for (final MapEntry(key: name, value: version) in versions.entries) {
      final overrides = editor.parseAt(
        section,
        orElse: () => wrapAsYamlNode(null),
      );
      if (overrides is YamlMap) {
        editor.update([...section, name], version);
      } else {
        editor.update(section, {name: version});
      }
    }
    return editor.toString();
  }

  /// The constraint that accepts any version, such as the one `dart fix`
  /// writes for a package it adds.
  static const String anyVersion = 'any';

  /// The prefix of `pub add` adding a dev dependency, as in `dev:lints`.
  static const String devPrefix = 'dev:';

  /// The packages [after] declares with [anyVersion] that [before] did not
  /// declare so, such as those `dart fix` adds, as `pub add` names them
  /// to pin each one to the version it resolves: a dev dependency
  /// prefixed with [devPrefix].
  static List<String> addedUnpinned(String before, String after) {
    final was = Pubspec.parse(before);
    final now = Pubspec.parse(after);
    bool isNew(Map<String, Object?> old, MapEntry<String, Object?> entry) =>
        entry.value == anyVersion && old[entry.key] != anyVersion;
    return [
      for (final entry in now.dependencies.entries)
        if (isNew(was.dependencies, entry)) entry.key,
      for (final entry in now.devDependencies.entries)
        if (isNew(was.devDependencies, entry)) '$devPrefix${entry.key}',
    ];
  }

  /// [pubspecYaml] without the direct and dev dependencies [names],
  /// keeping its formatting and comments.
  ///
  /// Returns the new text and the names removed; a name the pubspec
  /// doesn't declare is left out.
  static ({String yaml, List<String> removed}) remove(
    String pubspecYaml,
    Iterable<String> names,
  ) {
    final editor = YamlEditor(pubspecYaml);
    final removed = <String>[];
    for (final name in names) {
      for (final section in [
        Pubspec.dependenciesKey,
        Pubspec.devDependenciesKey,
      ]) {
        final path = [section, name];
        try {
          editor.parseAt(path);
        } on ArgumentError {
          continue;
        }
        editor.remove(path);
        removed.add(name);
        break;
      }
    }
    return (yaml: editor.toString(), removed: removed);
  }
}
