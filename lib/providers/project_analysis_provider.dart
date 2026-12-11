import 'dart:async';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/serial_runs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Watches the open project's saves, counted by [revision] (every save
/// by default), and, after one, waits for saves to pause, so a burst of
/// them is analyzed once; false when a newer save superseded this run,
/// whose result is then dropped.
Future<bool> savesPaused(Ref ref, {SettableProvider<int>? revision}) async {
  if (ref.watch(revision ?? savedFilesRevisionProvider) == 0) return true;
  await Future<void>.delayed(AppDuration.saveBurstPause);
  return ref.mounted;
}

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

/// An analysis of the open project, or null without one: `prepare`, given
/// the provider's ref and the project's folder, watches what the analysis
/// depends on and returns its run, which starts once saves pause (see
/// [savesPaused]; [revision] picks the saves that count) and the run
/// before it ended, one run at a time, on runs the provider owns. A newer
/// save or refresh supersedes a run, before it starts or while it runs,
/// and its result is then dropped (null).
FutureProvider<T?> projectAnalysisProvider<T>(
  ProjectAnalysisRun<T> Function(Ref ref, String projectPath) prepare, {
  SettableProvider<int>? revision,
}) {
  final runs = Provider<SerialRuns>((_) => SerialRuns());
  return FutureProvider<T?>((ref) async {
    final projectPath = ref.watch(currentProjectPathProvider);
    if (projectPath == null) return null;
    final run = prepare(ref, projectPath);
    final serial = ref.watch(runs);
    if (!await savesPaused(ref, revision: revision)) return null;
    return serial.run(run, isCurrent: () => ref.mounted);
  });
}
