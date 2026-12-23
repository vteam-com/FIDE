import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/package_dependency_graph.dart';
import 'package:fide/models/svg_size.dart';

/// Reads a project's package dependency graph through fCheck, which
/// reads its pubspec.yaml, pubspec.lock and package config and draws the
/// graph as `fcheck --svg` writes `fcheck_packages.svg`.
abstract final class PackageDependencyGraphReader {
  /// The graph of the project at [projectPath], read and drawn in an
  /// isolate, as it reads every package's pubspec.
  static Future<PackageDependencyGraph> read(String projectPath) =>
      Isolate.run(() => readSync(projectPath));

  /// The graph of the project at [projectPath], read and drawn on the
  /// calling isolate.
  static PackageDependencyGraph readSync(String projectPath) {
    final data = fcheck.loadPackageDependencyGraphData(Directory(projectPath));
    final svg = fcheck.exportSvgPackageDependencies(data);
    return PackageDependencyGraph(
      svg: utf8.encode(svg),
      size: sizeOf(svg),
      direct: data.dependencies.length,
      dev: data.devDependencies.length,
    );
  }

  /// The size [svg] is drawn at, as its root declares it ([SvgSize]); 0
  /// on a side it doesn't say.
  static Size sizeOf(String svg) {
    final size = SvgSize.of(svg);
    return Size(size.width ?? 0, size.height ?? 0);
  }
}
