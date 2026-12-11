import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// A provider of a plain value its readers [Settable.set]; see
/// [settableProvider].
typedef SettableProvider<T> = NotifierProvider<Settable<T>, T>;

/// A family of [SettableProvider]s, one per argument; see [settableFamily].
typedef SettableFamily<T, A> = NotifierProviderFamily<Settable<T>, T, A>;

/// Declares a [SettableProvider] starting at what [initial] returns; a
/// provider [initial] watches changing starts it over.
SettableProvider<T> settableProvider<T>(T Function(Ref ref) initial) =>
    NotifierProvider<Settable<T>, T>(() => Settable<T>(initial));

/// Declares a [SettableFamily] whose provider for an argument starts at
/// what [initial] returns for it.
SettableFamily<T, A> settableFamily<T, A>(T Function(Ref ref, A arg) initial) =>
    NotifierProvider.family<Settable<T>, T, A>(
      (arg) => Settable<T>((ref) => initial(ref, arg)),
    );

/// A plain value with no logic of its own, which any reader may [set] or
/// [update].
class Settable<T> extends Notifier<T> {
  /// Starts at what [_initial] returns, again each time a provider it
  /// watches changes.
  Settable(this._initial);

  /// Builds the starting value.
  final T Function(Ref ref) _initial;

  @override
  T build() => _initial(ref);

  /// Shows [value].
  void set(T value) => state = value;

  /// Shows what [change] makes of the current value.
  void update(T Function(T current) change) => state = change(state);
}

/// A revision counter: a [Settable] number its writers [bump] so its
/// watchers run again.
extension SettableRevision on Settable<int> {
  /// Counts one more revision.
  void bump() => update((revision) => revision + 1);
}
