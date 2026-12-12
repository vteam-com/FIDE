import 'package:fide/models/pub_outdated.dart';
import 'package:fide/models/pubspec.dart';
import 'package:yaml_edit/yaml_edit.dart';

/// Rewrites a pubspec's dependencies, raising constraints to newer
/// versions or removing packages: text in, text out, with no process or
/// disk access.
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
