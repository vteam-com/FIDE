import 'dart:convert';

import 'package:fide/constants/constants.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How long each panel action of the current project took the last time
/// it succeeded, by `CommandRunner.timingKey`: what its next run is
/// expected to take.
final taskDurationsProvider =
    NotifierProvider<TaskDurationsNotifier, Map<String, Duration>>(
      TaskDurationsNotifier.new,
    );

/// The durations of one project's panel actions, kept per project in
/// preferences, so a run's time to go is known from the first run after
/// a launch.
class TaskDurationsNotifier extends PersistedNotifier<Map<String, Duration>> {
  /// Starts with no durations; see [build].
  TaskDurationsNotifier() : super(const {});

  /// The project whose actions are timed; null without one.
  String? _projectPath;

  /// The load of the saved durations, which [record] waits for.
  Future<void> _loaded = Future.value();

  /// Starts from the durations saved for the current project, once
  /// preferences load; with none while no project is open; again each
  /// time another project opens.
  @override
  Map<String, Duration> build() {
    final durations = super.build();
    _projectPath = ref.watch(currentProjectPathProvider);
    _loaded = _projectPath == null ? Future.value() : load();
    return durations;
  }

  /// Records that the action under [key] took [took] to succeed: its next
  /// run is expected to take as long. Waits for the saved durations to
  /// load first, so they are kept, not saved over with this one alone.
  Future<void> record(String key, Duration took) async {
    // The ref of this build: unmounted once disposed or built again
    final built = ref;
    await _loaded;
    if (built.mounted) await persist({...state, key: took});
  }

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
