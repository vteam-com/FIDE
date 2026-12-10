import 'package:fide/models/git_remote.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/git_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The files a commit changed, read while an open commit row lists them.
final gitCommitFilesProvider = FutureProvider.autoDispose
    .family<List<GitCommitFile>, ({String root, String hash})>(
      (ref, commit) =>
          ref.read(gitServiceProvider).getCommitFiles(commit.root, commit.hash),
      retry: (_, _) => null,
    );

/// The web site of the repository at a root path, where its commits can
/// be opened; null when it has no such remote.
final gitRemoteProvider = FutureProvider.autoDispose.family<GitRemote?, String>(
  (ref, root) => ref.read(gitServiceProvider).getRemote(root),
  retry: (_, _) => null,
);
