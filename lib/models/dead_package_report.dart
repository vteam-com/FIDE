import 'package:fide/models/dead_package.dart';

/// What the dead package analyzer finds in a project: the packages its
/// pubspec.yaml declares that nothing uses.
class DeadPackageReport {
  /// Creates the report of [packages], declared in the pubspec at
  /// [pubspecPath].
  const DeadPackageReport({
    required this.pubspecPath,
    this.packages = const [],
  });

  /// No dead package, or a project the analyzer can't judge.
  static const DeadPackageReport none = DeadPackageReport(pubspecPath: '');

  /// The pubspec declaring them, by absolute path.
  final String pubspecPath;

  /// The dead packages, in pubspec.yaml's order.
  final List<DeadPackage> packages;

  /// The dead package [name]; null when it isn't dead.
  DeadPackage? of(String name) =>
      packages.where((package) => package.name == name).firstOrNull;

  /// The names of the dead packages code may remove.
  List<String> get removable => [
    for (final package in packages)
      if (package.canRemove) package.name,
  ];
}
