import 'dart:convert';

import 'package:fide/constants/constants.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How long each panel action of the current project took the last time
/// it succeeded, by `CommandRunner.timingKey`: what its next run is
/// expected to take.
final taskDurationsProvider =
    StateNotifierProvider<TaskDurationsNotifier, Map<String, Duration>>(
      (ref) => TaskDurationsNotifier(
        ref.watch(sharedPreferencesProvider.future),
        ref.watch(currentProjectPathProvider),
      ),
    );

/// The durations of one project's panel actions, kept per project in
/// preferences, so a run's time to go is known from the first run after
/// a launch.
class TaskDurationsNotifier extends PersistedNotifier<Map<String, Duration>> {
  /// Starts from the durations saved for the project at [_projectPath],
  /// once [prefs] loads; with none while no project is open.
  TaskDurationsNotifier(Future<SharedPreferences> prefs, this._projectPath)
    : super(prefs, const {}) {
    if (_projectPath != null) load();
  }

  /// The project whose actions are timed; null without one.
  final String? _projectPath;

  /// Records that the action under [key] took [took] to succeed: its next
  /// run is expected to take as long.
  Future<void> record(String key, Duration took) =>
      persist({...state, key: took});

  /// The durations saved for the project, or null when none were; throws
  /// for invalid saved data, which [load] ignores.
  @override
  Map<String, Duration>? read(SharedPreferences prefs) {
    final projectPath = _projectPath;
    final json = projectPath == null
        ? null
        : prefs.getString(_key(projectPath));
    if (json == null) return null;
    return {
      for (final MapEntry(:key, :value)
          in (jsonDecode(json) as Map<String, dynamic>).entries)
        key: Duration(milliseconds: value as int),
    };
  }

  /// Saves [durations] for the project, in milliseconds.
  @override
  Future<void> write(
    SharedPreferences prefs,
    Map<String, Duration> durations,
  ) async {
    final projectPath = _projectPath;
    if (projectPath == null) return;
    await prefs.setString(
      _key(projectPath),
      jsonEncode({
        for (final MapEntry(:key, :value) in durations.entries)
          key: value.inMilliseconds,
      }),
    );
  }

  /// Preferences key of the durations saved for [projectPath].
  static String _key(String projectPath) =>
      '${PrefKeys.taskDurationsPrefix}$projectPath';
}
