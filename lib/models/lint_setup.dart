import 'package:fide/models/pubspec.dart';
import 'package:fide/models/yaml_map.dart';
import 'package:yaml/yaml.dart';

/// Whether a project's `analysis_options.yaml` turns on lint rules, and
/// the recommended set added when it doesn't: `flutter_lints` for a
/// Flutter project, `lints` for plain Dart, as `flutter create` and
/// `dart create` set them up; without lint rules, `dart analyze` reports
/// only errors and warnings, and the quality score misses every lint.
class LintSetup {
  /// The setup of a project, [hasRules] telling whether it lints, which
  /// [package] recommends rules for it.
  const LintSetup({required this.hasRules, required this.package});

  /// The setup of the project whose pubspec.yaml is [pubspec] and whose
  /// `analysis_options.yaml` reads [options], null when it has none: it
  /// lints when the file includes a set of rules or lists rules of its
  /// own; a file YAML can't read is taken as linting, as `dart analyze`
  /// already reports it.
  factory LintSetup.of(Pubspec pubspec, String? options) => LintSetup(
    hasRules: _hasRules(options),
    package: pubspec.isFlutter ? flutterLints : dartLints,
  );

  /// The Flutter team's recommended lints, for Flutter projects.
  static const String flutterLints = 'flutter_lints';

  /// The Dart team's recommended lints, for plain Dart projects.
  static const String dartLints = 'lints';

  /// The key including another options file, such as a set of rules.
  static const String _includeKey = 'include';

  /// The key of the linter's section.
  static const String _linterKey = 'linter';

  /// The key of the rules in the linter's section.
  static const String _rulesKey = 'rules';

  /// The options file each package's recommended rules are in.
  static const Map<String, String> _includes = {
    flutterLints: 'package:flutter_lints/flutter.yaml',
    dartLints: 'package:lints/recommended.yaml',
  };

  /// Whether the project turns on lint rules.
  final bool hasRules;

  /// The package of recommended rules for the project.
  final String package;

  /// The options file [package]'s rules are in, as an `include:` names it.
  String get include => _includes[package]!;

  /// Whether [pubspec] already depends on [package], so only the options
  /// file needs it.
  bool isDeclaredIn(Pubspec pubspec) =>
      pubspec.devDependencies.containsKey(package) ||
      pubspec.dependencies.containsKey(package);

  /// [options], the text of `analysis_options.yaml` or null without one,
  /// including [package]'s rules: the `include:` line before the first
  /// line that isn't a comment or blank, so a header comment stays on
  /// top, everything else kept as written.
  String withInclude(String? options) {
    final line = '$_includeKey: $include\n';
    if (options == null || options.trim().isEmpty) return line;
    final lines = options.split('\n');
    final first = lines.indexWhere(_isSetting);
    if (first < 0) {
      return '${options.endsWith('\n') ? options : '$options\n'}\n$line';
    }
    // The line's own break, then the join's: a blank line after it
    return [...lines.take(first), line, ...lines.skip(first)].join('\n');
  }

  /// Whether [options], the text of `analysis_options.yaml` or null
  /// without one, turns on lint rules; see [LintSetup.of].
  static bool _hasRules(String? options) {
    // Nothing but comments: YAML reads no map, as for a malformed file
    if (options == null || !options.split('\n').any(_isSetting)) return false;
    final map = yamlMapOf(options);
    if (map == null) return true;
    final linter = map[_linterKey];
    final rules = linter is YamlMap ? linter[_rulesKey] : null;
    return map[_includeKey] != null ||
        (rules is YamlList && rules.isNotEmpty) ||
        (rules is YamlMap && rules.isNotEmpty);
  }

  /// Whether [line] of an options file holds a setting: neither blank nor
  /// a comment.
  static bool _isSetting(String line) {
    final trimmed = line.trim();
    return trimmed.isNotEmpty && !trimmed.startsWith('#');
  }
}
