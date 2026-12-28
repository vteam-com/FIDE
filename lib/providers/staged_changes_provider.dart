import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/providers/git_service_providers.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/services/staged_changes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A file whose diff is shown: its absolute path, its committed text and
/// the editor's.
typedef ShownDiff = ({String filePath, String committed, String modified});

/// What is staged of the changes of a [ShownDiff], read again each time
/// the repository is; null when the file isn't in the index, as a new one
/// or one with a merge conflict, whose changes are staged whole.
final stagedChangesProvider = FutureProvider.autoDispose
    .family<StagedChanges?, ShownDiff>((ref, shown) async {
      final projectPath = ref.watch(currentProjectPathProvider);
      if (projectPath == null) return null;
      ref.watch(gitRepoControllerProvider(projectPath));
      final staged = await ref
          .watch(gitDiffsProvider)
          .stagedContent(shown.filePath);
      if (staged == null) return null;
      return StagedChanges.compare(
        committed: shown.committed,
        staged: staged,
        modified: shown.modified,
      );
    });
