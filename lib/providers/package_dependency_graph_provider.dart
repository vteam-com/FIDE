import 'package:fide/models/package_dependency_graph.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/services/package_dependency_graph_reader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The open project's package dependency graph, as fCheck draws it; null
/// without a project. Read while the Package Dependencies view shows it,
/// so it is read again each time the view opens, after an upgrade or a
/// removal changed the packages.
final packageDependencyGraphProvider =
    FutureProvider.autoDispose<PackageDependencyGraph?>((ref) async {
      final projectPath = ref.watch(currentProjectPathProvider);
      if (projectPath == null) return null;
      return PackageDependencyGraphReader.read(projectPath);
    });
