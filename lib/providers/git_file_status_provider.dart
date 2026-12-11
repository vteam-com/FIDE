import 'package:fide/models/git_file_status.dart';
import 'package:fide/providers/git_diff_stats_provider.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// The Git status of the file at `path` in the repository at
/// `projectPath`, read from that repository's [GitRepoState] when shown,
/// by its path from the repository's top folder,
/// so it follows every reload instead of being stamped on the tree;
/// [GitFileStatus.clean] while the status is unknown or the folder isn't a
/// repository.
final gitFileStatusProvider = Provider.autoDispose
    .family<GitFileStatus, ({String projectPath, String path})>((ref, file) {
      // Git lists paths from the repository's top folder, which may sit
      // above the project's, as in a monorepo; with forward slashes
      final inProject = p.posix.joinAll(
        p.split(p.relative(file.path, from: file.projectPath)),
      );
      final location = ref.watch(gitRepoLocationProvider(file.projectPath));
      final relativePath = location.value?.pathOf(inProject) ?? inProject;
      return ref.watch(
        gitRepoControllerProvider(file.projectPath).select(
          (repo) =>
              repo.value?.status.statusOf(relativePath) ?? GitFileStatus.clean,
        ),
      );
    });
