import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/dart_package_config.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/dead_package.dart';
import 'package:fide/models/dead_package_report.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/pubspec.dart';
import 'package:fide/models/yaml_map.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/plugin_native_libraries.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// Finds the dead packages of a Dart or Flutter project: the direct and
/// dev dependencies of its pubspec.yaml that nothing uses, reading its
/// Dart files without resolving them, as fCheck's analyzers do.
///
/// A package is used when a Dart file of the project, generated ones
/// included, imports or exports one of its libraries, conditionally too;
/// when `analysis_options.yaml` includes its lints or names it as a
/// plugin; or when it works without being imported, so only the user can
/// tell: it declares commands (`executables`, a `bin` folder) or
/// build_runner builders (`build.yaml`), implements a federated plugin
/// for a platform, bundles assets or fonts, or, as a plugin, bundles a
/// third-party native library other native code or a package loading it
/// through `dart:ffi` may use ([PluginNativeLibraries]: the reCAPTCHA
/// Enterprise SDK Firebase Auth picks up, the SQLite drift loads). A
/// plugin bundling none, its native code only answering its own Dart API,
/// is dead when nothing imports it, and removed by code as any package. `flutter` is always used,
/// and `flutter_localizations` and `intl` are when gen-l10n generates the
/// localizations. A package `pub get` has not resolved is never judged.
///
/// A dependency is skipped, as in fCheck, when its line of pubspec.yaml
/// ends with `# ignore: fcheck_dead_package`.
///
/// Evaluation: FIDE finds these itself for now; once they prove useful,
/// the analysis moves into fCheck.
class DeadPackageAnalyzer {
  /// Creates a stateless analyzer.
  const DeadPackageAnalyzer();

  /// The name an `# ignore:` comment gives to skip the analyzer, in
  /// fCheck's naming.
  static const String ignoreName = 'fcheck_dead_package';

  /// build_runner's configuration file, in a package's folder.
  static const String _buildConfigFile = 'build.yaml';

  /// The `build.yaml` key declaring the builders a package offers.
  static const String _buildersKey = 'builders';

  /// The `analysis_options.yaml` key naming the files it includes.
  static const String _includeKey = 'include';

  /// The `analysis_options.yaml` key naming analyzer plugins, at its top
  /// level and under `analyzer:`.
  static const String _pluginsKey = 'plugins';

  /// The `analysis_options.yaml` section holding the legacy `plugins:`.
  static const String _analyzerKey = 'analyzer';

  /// The packages the localizations gen-l10n generates import.
  static const Set<String> _localizationPackages = {
    'flutter_localizations',
    'intl',
  };

  /// A comment skipping analyzers on a YAML line, the names after the
  /// colon.
  static final RegExp _lineIgnore = RegExp(r'#\s*ignore\s*:(.*)$');

  /// Reads the project at [projectPath]; synchronous, so run it off the
  /// UI thread. No package is judged without pubspec.yaml or before `pub
  /// get` wrote the package config.
  DeadPackageReport analyze(String projectPath) {
    final paths = ProjectPaths(projectPath);
    final yaml = ProjectConfigReader.readIfExistsSync(paths.pubspec);
    final configPath = p.join(projectPath, DartPackageConfig.file);
    final configJson = ProjectConfigReader.readIfExistsSync(configPath);
    if (yaml == null || configJson == null) return DeadPackageReport.none;
    final config = DartPackageConfig.parse(configJson, configPath: configPath);
    final pubspec = Pubspec.parse(yaml);
    final used = {
      Pubspec.flutterKey,
      if (pubspec.generatesLocalizations) ..._localizationPackages,
      ...importedPackages(projectPath),
      ..._analysisOptionsPackages(projectPath),
    };
    final lines = yaml.split('\n');
    DeadPackage? deadOf(String name, {required bool isDev}) {
      final line = pubspec.dependencyLines[name] ?? 1;
      if (used.contains(name) || _skips(lines[line - 1])) return null;
      final traits = _traitsOf(config, name);
      if (traits == null || _worksUnimported(traits, config, name)) {
        return null;
      }
      return DeadPackage(
        name: name,
        line: line,
        isDev: isDev,
        isPlugin: traits.isPlugin,
      );
    }

    return DeadPackageReport(
      pubspecPath: paths.pubspec,
      packages: [
        for (final name in pubspec.dependencies.keys)
          ?deadOf(name, isDev: false),
        for (final name in pubspec.devDependencies.keys)
          ?deadOf(name, isDev: true),
      ],
    );
  }

  /// The packages the Dart files of the project at [projectPath] import
  /// or export, by name, conditional URIs included.
  static Set<String> importedPackages(String projectPath) => {
    for (final path in const ProjectFileWalker().dartFilesSync(projectPath))
      for (final uri in _directiveUris(path)) ?packageOfUri(uri),
  };

  /// The URIs the imports and exports of the Dart file at [path] name;
  /// none when it can't be read.
  static Iterable<String> _directiveUris(String path) sync* {
    final String content;
    try {
      content = File(path).readAsStringSync();
    } on FileSystemException {
      return;
    }
    for (final directive in parseDart(
      content,
    ).unit.directives.whereType<NamespaceDirective>()) {
      for (final uri in [
        directive.uri,
        for (final configuration in directive.configurations) configuration.uri,
      ]) {
        if (uri.stringValue case final value?) yield value;
      }
    }
  }

  /// The packages the `analysis_options.yaml` of the project at
  /// [projectPath] uses: those whose lints it includes, and its analyzer
  /// plugins; none without the file or when it isn't YAML.
  static Set<String> _analysisOptionsPackages(String projectPath) {
    final yaml = ProjectConfigReader.readIfExistsSync(
      ProjectPaths(projectPath).analysisOptions,
    );
    final options = yaml == null ? null : yamlMapOf(yaml);
    if (options == null) return const {};
    final analyzer = options[_analyzerKey];
    return {
      for (final include in _names(options[_includeKey]))
        ?packageOfUri(include),
      ..._names(options[_pluginsKey]),
      if (analyzer is YamlMap) ..._names(analyzer[_pluginsKey]),
    };
  }

  /// The names [value] lists: a name, a list of them, or a map's keys.
  static Iterable<String> _names(Object? value) => switch (value) {
    final String name => [name],
    final YamlList list => list.whereType<String>(),
    final YamlMap map => map.keys.whereType<String>(),
    _ => const [],
  };

  /// The pubspec.yaml of the package [name] as [config] resolves it;
  /// null when it doesn't, or its pubspec can't be read.
  static Pubspec? _traitsOf(DartPackageConfig config, String name) {
    final root = _rootOf(config, name);
    if (root == null) return null;
    final yaml = ProjectConfigReader.readIfExistsSync(
      p.join(root, Pubspec.fileName),
    );
    return yaml == null ? null : Pubspec.parse(yaml);
  }

  /// Whether the package [name], declared by [pubspec], does its job
  /// without being imported: it declares commands or builders,
  /// implements a federated plugin, bundles files, or is a plugin
  /// bundling a native library.
  static bool _worksUnimported(
    Pubspec pubspec,
    DartPackageConfig config,
    String name,
  ) {
    if (pubspec.hasExecutables ||
        pubspec.implementsPlugin ||
        pubspec.bundlesFiles) {
      return true;
    }
    final root = _rootOf(config, name)!;
    return _hasCommands(root) ||
        _hasBuilders(root) ||
        (pubspec.isPlugin &&
            const PluginNativeLibraries()
                .of(root, dartPackages: config.libFolders.keys.toSet())
                .isNotEmpty);
  }

  /// The folder of the package [name], holding its pubspec.yaml; null
  /// when [config] doesn't resolve it.
  static String? _rootOf(DartPackageConfig config, String name) =>
      switch (config.libFolders[name]) {
        final lib? => p.dirname(lib),
        null => null,
      };

  /// Whether the package at [root] has Dart commands in its `bin` folder.
  static bool _hasCommands(String root) => const ProjectFileWalker()
      .dartFilesSync(p.join(root, ProjectPaths.binFolder))
      .isNotEmpty;

  /// Whether the package at [root] offers build_runner builders.
  static bool _hasBuilders(String root) {
    final yaml = ProjectConfigReader.readIfExistsSync(
      p.join(root, _buildConfigFile),
    );
    return yaml != null &&
        (yamlMapOf(yaml)?.containsKey(_buildersKey) ?? false);
  }

  /// Whether the pubspec.yaml [line] has a comment skipping the analyzer.
  static bool _skips(String line) {
    final names = _lineIgnore.firstMatch(line)?.group(1)?.split(',');
    return names?.any((name) => name.trim() == ignoreName) ?? false;
  }
}
