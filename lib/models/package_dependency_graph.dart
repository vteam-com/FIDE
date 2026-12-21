import 'dart:ui';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/locale_number.dart';
import 'package:flutter/foundation.dart';

/// The open project's package dependency graph as fCheck draws it: its
/// direct and dev dependencies, the packages they depend on layer by
/// layer, and the platforms each supports, as `fcheck_packages.svg`
/// shows them.
@immutable
class PackageDependencyGraph {
  /// Creates the graph drawn as [svg], [size] large, of [direct]
  /// dependencies and [dev] dev dependencies.
  const PackageDependencyGraph({
    required this.svg,
    required this.size,
    required this.direct,
    required this.dev,
  });

  /// How many dev dependencies pubspec.yaml declares.
  final int dev;

  /// How many regular dependencies pubspec.yaml declares.
  final int direct;

  /// The size the graph is drawn at, from its SVG's width and height.
  final Size size;

  /// The graph drawn by fCheck, as UTF-8 encoded SVG.
  final Uint8List svg;

  /// How many dependencies pubspec.yaml declares, as
  /// `26 dependencies, 3 dev`.
  String get countsText => countsOf(direct: direct, dev: dev);

  /// [direct] regular and [dev] dev dependencies on one line, as
  /// `26 dependencies, 3 dev`: every surface counting pubspec.yaml's
  /// dependencies tells them so.
  static String countsOf({required int direct, required int dev}) =>
      PackageStrings.dependenciesLocalizedDev(
        direct.count(
          PackageStrings.dependencyNoun,
          plural: PackageStrings.dependenciesNoun,
        ),
        dev.localized,
      );

  @override
  int get hashCode => Object.hash(Object.hashAll(svg), size, direct, dev);

  @override
  bool operator ==(Object other) =>
      other is PackageDependencyGraph &&
      other.size == size &&
      other.direct == direct &&
      other.dev == dev &&
      listEquals(other.svg, svg);
}
