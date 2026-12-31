import 'dart:async';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/providers/test_results_notifier.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/test_event_reader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'notifier_container.dart';
import 'test_run_events.dart';

void main() {
  /// A reader that read [events].
  TestEventReader readerOf(List<String> events) {
    final reader = TestEventReader(
      '/project',
      BuildOutput(onOutput: (_) {}, onError: (_) {}),
    );
    events.forEach(reader.add);
    return reader;
  }

  test('shows the results as they come, then as the run ended', () async {
    final container = prefsContainer();
    final notifier = container.read(testResultsProvider.notifier);
    final exit = Completer<int>();

    final run = notifier.follow((onEvent) {
      onEvent(readerOf(cartRunEvents('/project', isRunning: true)));
      return exit.future;
    });
    expect(container.read(testResultsProvider)!.isRunning, isTrue);
    await Future<void>.delayed(AppDuration.outputLogPublish * 2);
    expect(container.read(testResultsProvider)!.passed, 1);

    exit.complete(1);
    expect(await run, 1);
    final ended = container.read(testResultsProvider)!;
    expect(ended.isRunning, isFalse);
    expect(ended.running, isNull);
    expect(ended.failed, 1);
  });

  test('a run of no test leaves no results, and a run superseded shows '
      'nothing', () async {
    final container = prefsContainer();
    final notifier = container.read(testResultsProvider.notifier);
    final exit = Completer<int>();
    late TestEventListener tell;
    final superseded = notifier.follow((onEvent) {
      tell = onEvent;
      return exit.future;
    });

    await notifier.follow((_) async => 0);
    tell(readerOf(cartRunEvents('/project')));
    exit.complete(0);
    await superseded;

    expect(container.read(testResultsProvider), isNull);
  });
}
