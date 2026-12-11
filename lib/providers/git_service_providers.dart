/// The providers of the Git services, each running git through one [GitRunner].
library;

import 'package:fide/providers/platform_service_providers.dart';
import 'package:fide/services/git_diff_stats_reader.dart';
import 'package:fide/services/git_diffs.dart';
import 'package:fide/services/git_history.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/git_status_reader.dart';
import 'package:fide/services/git_work_tree.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the [GitRunner] every Git service runs git through.
final gitRunnerProvider = Provider<GitRunner>(
  (ref) => GitRunner(ref.watch(processRunnerProvider)),
);

/// Provides the [GitStatusReader]; override in tests to stub the status.
final gitStatusReaderProvider = Provider<GitStatusReader>(
  (ref) => GitStatusReader(
    ref.watch(gitRunnerProvider),
    entries: ref.watch(fileEntryServiceProvider),
  ),
);

/// Provides the [GitHistory]; override in tests to stub commits and syncs.
final gitHistoryProvider = Provider<GitHistory>(
  (ref) => GitHistory(ref.watch(gitRunnerProvider)),
);

/// Provides the [GitDiffs]; override in tests to stub diffs.
final gitDiffsProvider = Provider<GitDiffs>(
  (ref) => GitDiffs(
    ref.watch(gitRunnerProvider),
    status: ref.watch(gitStatusReaderProvider),
    reader: ref.watch(fileContentReaderProvider),
    entries: ref.watch(fileEntryServiceProvider),
  ),
);

/// Provides the [GitDiffStatsReader]; override in tests to stub line
/// counts.
final gitDiffStatsReaderProvider = Provider<GitDiffStatsReader>(
  (ref) => GitDiffStatsReader(
    ref.watch(gitRunnerProvider),
    reader: ref.watch(fileContentReaderProvider),
    entries: ref.watch(fileEntryServiceProvider),
  ),
);

/// Provides the [GitWorkTree]; override in tests to stub Git actions.
final gitWorkTreeProvider = Provider<GitWorkTree>(
  (ref) => GitWorkTree(
    ref.watch(gitRunnerProvider),
    entries: ref.watch(fileEntryServiceProvider),
  ),
);
