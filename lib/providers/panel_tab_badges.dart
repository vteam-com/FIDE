import 'package:fide/models/project_quality.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/follow_busy.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What [read] takes from the open project's repository state, through
/// [watchFollowed], so a tab's badge never starts reading the repository;
/// [none] without a project, a repository or a state read yet. Following
/// the open project's member only, the badges let a closed project's
/// repository state go, as `keepWhileOpen` does.
R _followRepo<R>(
  Ref ref,
  R Function(GitRepoState repo) read, {
  required R none,
}) {
  final projectPath = ref.watch(currentProjectPathProvider);
  if (projectPath == null) return none;
  return watchFollowed(ref, gitRepoControllerProvider(projectPath), (
    AsyncValue<GitRepoState> repo,
  ) {
    final value = repo.value;
    return value == null ? none : read(value);
  }, none: none);
}

/// Whether the open project's repository has local commits its upstream
/// lacks, waiting to be pushed, as the Git tab's green dot flags.
final gitPendingPushProvider = Provider<bool>(
  (ref) => _followRepo(ref, (repo) => repo.ahead > 0, none: false),
);

/// Number of files the open project's Git repository has changes in,
/// flagged on the Git tab; zero without a project or a repository.
final gitChangeCountProvider = Provider<int>(
  (ref) => _followRepo(ref, (repo) => repo.status.changedFileCount, none: 0),
);

/// How many quality issues the Test tab's Quality view lists: the Test
/// tab's badge and its Quality sub tab's count, so both tell the same
/// number; followed, so the badge never starts the analyses (zero until
/// they ran).
final qualityIssueCountProvider = follow(
  projectQualityProvider,
  (ProjectQuality? quality) => quality?.issues.length ?? 0,
  none: 0,
);
