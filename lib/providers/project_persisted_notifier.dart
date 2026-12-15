import 'dart:convert';

import 'package:fide/providers/persisted_notifier.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A [PersistedNotifier] keeping one value per project, as JSON, under
/// [_keyPrefix] then the project's path: it starts again from the value
/// saved for the current project each time another one opens, and has
/// nothing to save while none is open. A subclass only says how its value
/// is decoded ([fromJson]) and encoded ([toJson]).
abstract class ProjectPersistedNotifier<T> extends PersistedNotifier<T> {
  /// Starts at [_initial] until [load] restores the value saved for the
  /// project under [_keyPrefix].
  ProjectPersistedNotifier(this._initial, this._keyPrefix);

  /// The value shown until [load] restores the one saved for the project.
  final T _initial;

  /// What the preference key of a project's value starts with.
  final String _keyPrefix;

  /// The project whose value is shown and saved; null without one.
  String? _projectPath;

  /// The load of the value saved for the project, done at once without
  /// one.
  Future<void> _loaded = Future.value();

  /// Ends once the value saved for the current project is loaded, or
  /// couldn't be: what a change to merge with it waits for.
  @protected
  Future<void> get loaded => _loaded;

  /// Starts from the value saved for the current project, once preferences
  /// load; again each time another project opens.
  @override
  T build() {
    final initial = super.build();
    _projectPath = ref.watch(currentProjectPathProvider);
    _loaded = _projectPath == null ? Future.value() : load();
    return initial;
  }

  @override
  T initialValue() => _initial;

  /// The value [json], decoded from what [toJson] saved; throws for
  /// invalid saved data, which [load] ignores.
  @protected
  T fromJson(Object? json);

  /// Shows and saves what [change] makes of the value, once the one saved
  /// for the project loaded, so that one is changed, not saved over.
  @protected
  Future<void> persistChange(T Function(T value) change) async {
    // The ref of this build: unmounted once disposed or built again
    final built = ref;
    await loaded;
    if (!built.mounted) return;
    await persist(change(state));
  }

  /// Shows [value], that of the project at [projectPath], and saves it for
  /// that project, while it is the current one: a value ending after the
  /// user switched projects is dropped, never shown in nor saved for
  /// another project.
  @protected
  Future<void> persistFor(String projectPath, T value) async {
    if (projectPath != _projectPath) return;
    await persist(value);
  }

  /// The value saved for the project, or null when none was or no project
  /// is open.
  @override
  T? read(SharedPreferences prefs) {
    final projectPath = _projectPath;
    final json = projectPath == null
        ? null
        : prefs.getString(_key(projectPath));
    return json == null ? null : fromJson(jsonDecode(json));
  }

  /// [value] as JSON, which [fromJson] reads back.
  @protected
  Object? toJson(T value);

  /// Saves [value] for the project; nothing without one.
  @override
  Future<void> write(SharedPreferences prefs, T value) async {
    final projectPath = _projectPath;
    if (projectPath == null) return;
    await prefs.setString(_key(projectPath), jsonEncode(toJson(value)));
  }

  /// Preferences key of the value saved for [projectPath].
  String _key(String projectPath) => '$_keyPrefix$projectPath';
}
