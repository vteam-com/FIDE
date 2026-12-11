import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps the autoDispose provider building on [ref], the state of the
/// project at [projectPath], alive while that project is open, so its
/// work survives switching tabs, then lets it go once another project
/// opens, as switching projects resets every per-project state.
void keepWhileOpen(Ref ref, String projectPath) {
  if (ref.read(openProjectPath) != projectPath) return;
  final link = ref.keepAlive();
  ref.listen(openProjectPath, (_, open) {
    if (open != projectPath) link.close();
  });
}
