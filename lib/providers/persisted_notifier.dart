import 'package:fide/services/generations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'persisted_notifier.persisted_enum_notifier.dart';

/// Logs the preferences that could not be read or saved.
final Logger _logger = Logger('PersistedNotifier');

/// The app's preferences, loaded once; every [PersistedNotifier] is wired
/// from it, and tests override it to control when they load. Never
/// retried: preferences are optional, and a retry would build every
/// [PersistedNotifier] again, dropping the values they show.
final sharedPreferencesProvider = FutureProvider<SharedPreferences>(
  (_) => SharedPreferences.getInstance(),
  retry: (_, _) => null,
);

/// A [Notifier] whose value is kept in one preference across launches:
/// [load] restores the saved value and [persist] shows and saves a new
/// one. Preferences are optional: a failed load or save leaves the value
/// shown as it is, and a load ending after [persist] showed a newer value,
/// or after the notifier was built again, keeps that one. A subclass only
/// says what it starts at ([initialValue]) and how its value is [read]
/// and written ([write]).
abstract class PersistedNotifier<T> extends Notifier<T> {
  /// The preferences the value is saved in.
  late Future<SharedPreferences> _prefs;

  /// Started by each value [persist] shows, so a [load] that ends after
  /// one doesn't overwrite it.
  final Generations _persisted = Generations();

  /// Starts at [initialValue] until [load] restores the saved value.
  @override
  T build() {
    _prefs = ref.watch(sharedPreferencesProvider.future);
    return initialValue();
  }

  /// The value shown until [load] restores the saved one, read as the
  /// notifier builds, so it may watch other providers through [ref].
  @protected
  T initialValue();

  /// The value saved in [prefs], or null when none was.
  @protected
  T? read(SharedPreferences prefs);

  /// Saves [value] in [prefs].
  @protected
  Future<void> write(SharedPreferences prefs, T value);

  /// Restores the saved value, keeping the current one when none was saved
  /// or could be read, or [persist] showed another meanwhile.
  Future<void> load() async {
    // The ref of this build: unmounted once disposed or built again
    final built = ref;
    final persisted = _persisted.current;
    final T? saved;
    try {
      saved = read(await _prefs);
    } on Exception catch (e) {
      // The platform's store failing, or a saved text that isn't JSON
      _logger.warning('Preference not restored: $e');
      return;
    } on TypeError catch (e) {
      // A value saved in another shape, by an older version of the app
      _logger.warning('Saved preference of another shape ignored: $e');
      return;
    }
    if (saved != null && built.mounted && _persisted.holds(persisted)) {
      state = saved;
    }
  }

  /// Shows [value] and saves it for the next launch.
  @protected
  Future<void> persist(T value) async {
    _persisted.supersede();
    state = value;
    try {
      await write(await _prefs, value);
    } on Exception catch (e) {
      // The value is shown either way
      _logger.warning('Preference not saved: $e');
    }
  }
}
