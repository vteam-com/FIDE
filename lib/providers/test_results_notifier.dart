import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/test_results.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/services/debouncer.dart';
import 'package:fide/services/generations.dart';
import 'package:fide/services/test_event_reader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The results of the open project's last test run, or of the one going
/// on; null before any; see [TestResultsNotifier].
final testResultsProvider = NotifierProvider<TestResultsNotifier, TestResults?>(
  TestResultsNotifier.new,
);

/// Follows a test run, its results shown at most every
/// [AppDuration.outputLogPublish], as tests end by the hundred; forgotten
/// when the project changes, whatever its run still tells.
class TestResultsNotifier extends Notifier<TestResults?> {
  final Generations _runs = Generations();

  final Throttle _publish = Throttle(AppDuration.outputLogPublish);

  @override
  TestResults? build() {
    ref.watch(openProjectPath);
    ref.onDispose(() {
      _runs.supersede();
      _publish.cancel();
    });
    return null;
  }

  /// Shows the results of [run] as its tests end, given what to call at
  /// each event, in place of those of the run before, then as they are
  /// once it ended; none when it ran no test. Returns what [run] returns.
  Future<int> follow(
    Future<int> Function(TestEventListener onEvent) run,
  ) async {
    final id = _runs.start();
    _publish.cancel();
    TestEventReader? read;
    state = const TestResults();
    try {
      return await run((events) {
        if (!_runs.holds(id)) return;
        read = events;
        _publish.run(() => state = events.results);
      });
    } finally {
      if (_runs.holds(id)) {
        _publish.cancel();
        state = read?.results.ended;
      }
    }
  }
}
