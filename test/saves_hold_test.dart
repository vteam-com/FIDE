import 'dart:async';
import 'dart:math' as math;

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/providers/ai_chat_notifier.dart';
import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/providers/project_analysis_provider.dart';
import 'package:fide/providers/saves_hold.dart';
import 'package:fide/providers/settable.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'open_project_helper.dart';

/// How many times [_counted] ran.
int _runs = 0;

/// An analysis counting its runs.
final _counted = projectAnalysisProvider<int>(
  (_, _) =>
      () async => ++_runs,
);

void main() {
  late ProviderContainer container;

  /// Longer than a pause between saves.
  final pause = AppDuration.saveBurstPause * 2;

  /// How many saves come in a burst.
  const burst = 5;

  /// Saves [burst] files in a row, then lets saves pause.
  Future<void> saveBurst() async {
    for (var i = 0; i < burst; i++) {
      container.read(savedFilesRevisionProvider.notifier).bump();
      await Future<void>.delayed(Duration.zero);
    }
    await Future<void>.delayed(pause);
  }

  /// Lets the analyses invalidated run again.
  Future<void> settle() => container.read(_counted.future);

  /// Holds the saves back, as a task does.
  void Function() hold() => container.read(savesHoldProvider.notifier).hold();

  setUp(() async {
    _runs = 0;
    container = ProviderContainer();
    addTearDown(container.dispose);
    openProjectAt(container, '/p');
    container.listen(_counted, (_, _) {});
    await settle();
    expect(_runs, 1);
  });

  test('the analyses run a few at a time, each in turn', () async {
    final holds = <Completer<void>>[];
    var running = 0;
    var mostRunning = 0;
    // Each analysis held until the test lets it end
    final analyses = [
      for (var i = 0; i < AppMetric.analysisRunsMax * 2; i++)
        projectAnalysisProvider<int>(
          (_, _) => () async {
            mostRunning = math.max(mostRunning, ++running);
            final hold = Completer<void>();
            holds.add(hold);
            await hold.future;
            running--;
            return i;
          },
        ),
    ];
    for (final analysis in analyses) {
      container.listen(analysis, (_, _) {});
    }
    await pumpEventQueue();
    expect(holds, hasLength(AppMetric.analysisRunsMax));

    while (holds.any((hold) => !hold.isCompleted)) {
      holds.firstWhere((hold) => !hold.isCompleted).complete();
      await pumpEventQueue();
    }

    expect(holds, hasLength(analyses.length));
    expect(mostRunning, AppMetric.analysisRunsMax);
    for (final (i, analysis) in analyses.indexed) {
      expect(await container.read(analysis.future), i);
    }
  });

  test('saves made while held rerun the analyses once, as the hold '
      'ends', () async {
    final release = hold();
    await saveBurst();
    await saveBurst();
    await settle();
    expect(_runs, 1);

    release();
    await settle();
    expect(_runs, 2);

    // A second release changes nothing
    release();
    await saveBurst();
    await settle();
    expect(_runs, 3);
  });

  test('a save made before the hold waits for it too', () async {
    container.read(savedFilesRevisionProvider.notifier).bump();
    final release = hold();
    await Future<void>.delayed(pause);
    await settle();
    expect(_runs, 1);

    release();
    await settle();
    expect(_runs, 2);
  });

  test('the analyses wait for the last hold to end', () async {
    final first = hold();
    final second = hold();
    await saveBurst();

    first();
    await settle();
    expect(_runs, 1);
    second();
    await settle();
    expect(_runs, 2);
  });

  test('ending a hold with no save made meanwhile reruns nothing', () async {
    hold()();
    await Future<void>.delayed(pause);
    await settle();
    expect(_runs, 1);
  });

  test('a project switch ends every hold', () async {
    final release = hold();
    expect(container.read(savesHeld), isTrue);

    openProjectAt(container, '/q');

    expect(container.read(savesHeld), isFalse);
    // The release of a hold the switch ended ends no newer one
    final newer = hold();
    release();
    expect(container.read(savesHeld), isTrue);
    newer();
  });

  test('whileSavesHeld releases the hold however its work ends', () async {
    await expectLater(
      whileSavesHeld<void>(container.read, () async {
        expect(container.read(savesHeld), isTrue);
        throw StateError('failed');
      }),
      throwsStateError,
    );
    expect(container.read(savesHeld), isFalse);
  });

  test('a blocking task ends its hold once, as its outcome shows', () {
    var ended = 0;
    final task = BlockingTask('Fixing', onWorkEnded: () => ended++);

    task.end(const ActionOutcome.info('Done'));
    expect(ended, 1);
    expect(task.outcome.value, isNotNull);
    task.dispose();
    expect(ended, 1);
  });

  test('a blocking task ending without an outcome ends its hold', () {
    var ended = 0;
    BlockingTask('Fixing', onWorkEnded: () => ended++).dispose();
    expect(ended, 1);
  });

  test('an AI task holds the saves back until it ends or stops', () {
    final chat = container.read(aiChatProvider.notifier);

    final id = chat.beginTask('Translate')!;
    expect(container.read(savesHeld), isTrue);
    chat.endTask(id, 'Translated');
    expect(container.read(savesHeld), isFalse);

    chat.beginTask('Translate');
    expect(container.read(savesHeld), isTrue);
    chat.cancel();
    expect(container.read(savesHeld), isFalse);
  });

  test('a project switch stops the AI task and its hold', () {
    container.read(aiChatProvider.notifier).beginTask('Translate');

    openProjectAt(container, '/q');

    expect(container.read(aiChatProvider).isBusy, isFalse);
    expect(container.read(savesHeld), isFalse);
  });
}
