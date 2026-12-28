import 'package:fide/models/git_change_stats.dart';
import 'package:fide/models/git_commit.dart';
import 'package:fide/models/git_repo_location.dart';
import 'package:fide/models/git_status.dart';
import 'package:fide/models/git_sync_counts.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/git_diff_stats_reader.dart';
import 'package:fide/services/git_diffs.dart';
import 'package:fide/services/git_history.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/git_status_reader.dart';
import 'package:fide/services/git_work_tree.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_riverpod/misc.dart';

/// A runner of the real git, which the fakes below never call.
const GitRunner _unusedRunner = GitRunner(ProcessRunner());

/// A repository whose status [status] builds, answered without running
/// git.
class FakeGitStatusReader extends GitStatusReader {
  /// Creates the reader answering [status].
  FakeGitStatusReader(this.statusOf) : super(_unusedRunner);

  /// Builds the repository's status.
  final GitStatus Function() statusOf;

  @override
  Future<GitRepoLocation?> repoLocation(String path) async => null;

  @override
  Future<GitStatus> status(String path) async => statusOf();
}

/// A repository without commits nor remote.
class FakeGitHistory extends GitHistory {
  /// Creates the history.
  const FakeGitHistory() : super(_unusedRunner);

  @override
  Future<bool> canAmend(String path) async => false;

  @override
  Future<bool> fetch(String path) async => false;

  @override
  Future<List<GitCommit>> recentCommits(String path, {int count = 0}) async =>
      [];

  @override
  Future<GitSyncCounts> syncCounts(String path) async => GitSyncCounts.none;
}

/// A repository whose changes count no lines.
class FakeGitDiffStatsReader extends GitDiffStatsReader {
  /// Creates the counter.
  FakeGitDiffStatsReader() : super(_unusedRunner);

  @override
  Future<GitChangeStats> changeStats(
    String projectPath,
    GitStatus status,
  ) async => GitChangeStats.none;
}

/// A repository whose staged changes diff as [staged], and whose HEAD
/// holds [headText] for any file.
class FakeGitDiffs extends GitDiffs {
  /// Creates the diffs answering [staged].
  FakeGitDiffs({this.staged = ''}) : super(_unusedRunner);

  /// The staged changes' diff.
  final String staged;

  /// What HEAD holds of any file, or null when it's not committed.
  String? headText;

  /// What the index holds of any file, or null when it isn't in it.
  String? stagedText;

  @override
  Future<String?> stagedContent(String filePath) async => stagedText;

  @override
  Future<String> stagedDiff(String path) async => staged;

  @override
  Future<({String oldText, String newText})?> diffAgainstHead(
    String filePath, {
    String? newText,
  }) async {
    final oldText = headText;
    if (oldText == null) return null;
    return (oldText: oldText, newText: newText!);
  }
}

/// A work tree staging a file's text as the [_diffs]' staged one.
class FakeGitWorkTree extends GitWorkTree {
  /// Creates the work tree.
  const FakeGitWorkTree(this._diffs) : super(_unusedRunner);

  final FakeGitDiffs _diffs;

  @override
  Future<void> stageContent(String path, String file, String content) async =>
      _diffs.stagedText = content;
}

/// Overrides answering the Git panel of a repository whose status
/// [status] builds, without commits, remote nor line counts, its staged
/// changes diffing as [stagedDiff].
List<Override> fakeGitOverrides(
  GitStatus Function() status, {
  String stagedDiff = '',
}) => [
  gitStatusReaderProvider.overrideWithValue(FakeGitStatusReader(status)),
  gitHistoryProvider.overrideWithValue(const FakeGitHistory()),
  gitDiffStatsReaderProvider.overrideWithValue(FakeGitDiffStatsReader()),
  gitDiffsProvider.overrideWithValue(FakeGitDiffs(staged: stagedDiff)),
];
