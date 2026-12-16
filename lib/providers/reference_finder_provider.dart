import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/reference_finder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Finds where the open project uses a declaration, and resolves its code
/// for the project-wide analyses ([ReferenceFinder.runResolved]); null
/// while no project is open. Its background analysis stops when the
/// project closes, and starts again for the next one.
final referenceFinderProvider = Provider<ReferenceFinder?>((ref) {
  final projectPath = ref.watch(currentProjectPathProvider);
  if (projectPath == null) return null;
  final finder = ReferenceFinder(
    projectPath: projectPath,
    dartSdkPath: () => requireDartSdkPath(ref),
  );
  ref.onDispose(finder.dispose);
  return finder;
});
