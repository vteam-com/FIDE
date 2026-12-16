import 'dart:async';
import 'dart:isolate';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/saves_paused.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/analysis_queue.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// Completes once the provider building with [ref] is disposed or built
/// again, as a newer save or refresh supersedes its run: the `stop` a run
/// that can stop early, such as `dart analyze`'s process, is given.
Future<void> runSuperseded(Ref ref) {
  final superseded = Completer<void>();
  ref.onDispose(superseded.complete);
  return superseded.future;
}

/// One run of an analysis of the project, as [projectAnalysisProvider]'s
/// `prepare` returns it.
typedef ProjectAnalysisRun<T> = Future<T> Function();

/// The queue every [projectAnalysisProvider]'s runs share, so at most
/// [AppMetric.analysisRunsMax] run at once; kept for the app's life.
final analysisQueueProvider = Provider<AnalysisQueue>((_) => AnalysisQueue());

/// An analysis of the open project, or null without one: `prepare`, given
/// the provider's ref and the project's folder, watches what the analysis
/// depends on and returns its run, which waits its turn in the queue all
/// analyses share ([analysisQueueProvider]), starting once the run of this
/// analysis before it ended, and runs again once saves pause (see
/// [whenSavesPause]; [revision] picks the saves that count). A newer save
/// or refresh supersedes a run, before it starts or while it runs, and its
/// result is then dropped (null).
FutureProvider<T?> projectAnalysisProvider<T>(
  ProjectAnalysisRun<T> Function(Ref ref, String projectPath) prepare, {
  SettableProvider<int>? revision,
}) {
  // This analysis in the queue: its runs never overlap one another
  final owner = Object();
  return FutureProvider<T?>((ref) async {
    final projectPath = ref.watch(currentProjectPathProvider);
    if (projectPath == null) return null;
    whenSavesPause(
      ref,
      ref.invalidateSelf,
      revisions: revision == null ? null : [revision],
    );
    final run = prepare(ref, projectPath);
    final queue = ref.watch(analysisQueueProvider);
    return queue.run(owner, run, isCurrent: () => ref.mounted);
  });
}

/// A [projectAnalysisProvider] whose run is [analyze], given the analyzer
/// [analyzer] provides and the project's folder, off the UI thread
/// ([Isolate.run]); [analyze] must capture nothing an isolate can't
/// receive, such as a tear-off of the analyzer's method.
FutureProvider<T?> isolatedAnalysisProvider<T, A>(
  ProviderListenable<A> analyzer,
  T Function(A analyzer, String projectPath) analyze,
) => projectAnalysisProvider<T>((ref, projectPath) {
  final watched = ref.watch(analyzer);
  return () => Isolate.run(() => analyze(watched, projectPath));
});
