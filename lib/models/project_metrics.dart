import 'package:fide/models/dependency_version.dart';
import 'package:fide/models/pubspec.dart';
import 'package:flutter/foundation.dart';

/// What the project overview and the title bar show about a project; produced by `ProjectAnalyzer`
/// and cached per project by `ProjectMetricsNotifier`.
///
/// The JSON keys match the map this class replaced, so existing caches
/// still load.
class ProjectMetrics {
  /// Nothing analyzed yet.
  static const ProjectMetrics empty = ProjectMetrics();

  /// Pubspec `name`.
  final String? name;

  /// Pubspec `version`.
  final String? version;

  /// [version] as shown beside the project's name (`v1.2.0+3`), null
  /// when its pubspec.yaml has none.
  String? get versionLabel => Pubspec.versionLabelOf(version);

  /// Pubspec `description`.
  final String? description;

  /// Direct dependencies mapped to their version.
  final Map<String, DependencyVersion> dependencies;

  /// Dev dependencies mapped to their version.
  final Map<String, DependencyVersion> devDependencies;

  /// Whether the project takes the package named [name] from pub.dev, as
  /// its pubspec.yaml declares it; true for a package it doesn't declare.
  /// A path, git or SDK package has no changelog there, or another's.
  bool isHostedPackage(String name) =>
      (dependencies[name] ?? devDependencies[name])?.isHosted ?? true;

  /// File count per extension.
  final Map<String, int> fileStats;

  /// Directory count per tracked top-level folder.
  final Map<String, int> directoryStructure;

  /// Creates metrics from an analysis.
  const ProjectMetrics({
    this.name,
    this.version,
    this.description,
    this.dependencies = const {},
    this.devDependencies = const {},
    this.fileStats = const {},
    this.directoryStructure = const {},
  });

  /// Reads metrics saved by [toJson].
  factory ProjectMetrics.fromJson(Map<String, dynamic> json) {
    Map<String, T> mapOf<T>(String key) =>
        (json[key] as Map<String, dynamic>?)?.cast<String, T>() ?? {};
    Map<String, DependencyVersion> versionsOf(String key) => mapOf<String>(
      key,
    ).map((name, label) => MapEntry(name, DependencyVersion.fromJson(label)));
    return ProjectMetrics(
      name: json['name'] as String?,
      version: json['version'] as String?,
      description: json['description'] as String?,
      dependencies: versionsOf('dependencies'),
      devDependencies: versionsOf('devDependencies'),
      fileStats: mapOf<int>('fileStats'),
      directoryStructure: mapOf<int>('directoryStructure'),
    );
  }

  /// Total number of files counted.
  int get totalFiles => fileStats.values.fold(0, (sum, count) => sum + count);

  @override
  int get hashCode => Object.hash(
    name,
    version,
    description,
    dependencies.length,
    fileStats.length,
    totalFiles,
  );

  /// Compares by value, so measuring an unchanged project again notifies
  /// nothing that shows its metrics.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectMetrics &&
          other.name == name &&
          other.version == version &&
          other.description == description &&
          mapEquals(other.dependencies, dependencies) &&
          mapEquals(other.devDependencies, devDependencies) &&
          mapEquals(other.fileStats, fileStats) &&
          mapEquals(other.directoryStructure, directoryStructure);

  /// The metrics as JSON for the per-project cache.
  Map<String, dynamic> toJson() => {
    'name': ?name,
    'version': ?version,
    'description': ?description,
    'dependencies': _versionsToJson(dependencies),
    'devDependencies': _versionsToJson(devDependencies),
    'fileStats': fileStats,
    'totalFiles': totalFiles,
    'directoryStructure': directoryStructure,
  };

  /// [versions] as JSON, each version as its label.
  static Map<String, String> _versionsToJson(
    Map<String, DependencyVersion> versions,
  ) => versions.map((name, version) => MapEntry(name, version.toJson()));
}
