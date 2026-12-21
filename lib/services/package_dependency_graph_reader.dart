import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/models/package_dependency_graph.dart';
import 'package:xml/xml.dart';

/// Reads a project's package dependency graph through fCheck, which
/// reads its pubspec.yaml, pubspec.lock and package config and draws the
/// graph as `fcheck --svg` writes `fcheck_packages.svg`.
abstract final class PackageDependencyGraphReader {
  /// The SVG attribute holding the drawing's width.
  static const String _widthAttribute = 'width';

  /// The SVG attribute holding the drawing's height.
  static const String _heightAttribute = 'height';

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

  /// The size [svg] is drawn at, from its root's width and height; empty
  /// when it names none.
  static Size sizeOf(String svg) {
    final root = XmlDocument.parse(svg).rootElement;
    double read(String name) =>
        double.tryParse(root.getAttribute(name) ?? '') ?? 0;
    return Size(read(_widthAttribute), read(_heightAttribute));
  }
}
