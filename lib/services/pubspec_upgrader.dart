import 'package:fide/models/pub_outdated.dart';
import 'package:yaml_edit/yaml_edit.dart';

/// Rewrites pubspec constraints to newer versions: text in, text out, with
/// no process or disk access.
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
}
