import 'package:fide/constants/constants.dart';
import 'package:fide/providers/project_persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How long each panel action of the current project took the last time
/// it succeeded, by `CommandRunner.timingKey`: what its next run is
/// expected to take.
final taskDurationsProvider =
    NotifierProvider<TaskDurationsNotifier, Map<String, Duration>>(
      TaskDurationsNotifier.new,
    );

/// The durations of one project's panel actions, kept per project in
/// preferences, in milliseconds, so a run's time to go is known from the
/// first run after a launch.
class TaskDurationsNotifier
    extends ProjectPersistedNotifier<Map<String, Duration>> {
  /// Starts with no durations, then those saved for the current project.
  TaskDurationsNotifier() : super(const {}, PrefKeys.taskDurationsPrefix);

  @override
  Map<String, Duration> fromJson(Object? json) => {
    for (final MapEntry(:key, :value) in (json as Map<String, dynamic>).entries)
      key: Duration(milliseconds: value as int),
  };

  /// Records that the action under [key] took [took] to succeed: its next
  /// run is expected to take as long. Waits for the saved durations to
  /// load first, so they are kept, not saved over with this one alone.
  Future<void> record(String key, Duration took) async {
    // The ref of this build: unmounted once disposed or built again
    final built = ref;
    await loaded;
    if (built.mounted) await persist({...state, key: took});
  }

  @override
  Object? toJson(Map<String, Duration> value) => {
    for (final MapEntry(:key, value: took) in value.entries)
      key: took.inMilliseconds,
  };
}
