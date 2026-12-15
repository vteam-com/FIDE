import 'package:fide/constants/constants.dart';
import 'package:fide/providers/project_persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The open project's watch expressions; see [WatchExpressionsNotifier].
final watchExpressionsProvider =
    NotifierProvider<WatchExpressionsNotifier, List<String>>(
      WatchExpressionsNotifier.new,
    );

/// The expressions the debugger evaluates wherever the app pauses, in the
/// order added, kept per project.
class WatchExpressionsNotifier extends ProjectPersistedNotifier<List<String>> {
  /// Starts with none, then those saved for the current project.
  WatchExpressionsNotifier() : super(const [], PrefKeys.watchExpressionsPrefix);

  /// Adds [expression], trimmed, unless it is blank or listed already.
  Future<void> add(String expression) {
    final trimmed = expression.trim();
    return persistChange(
      (watches) => trimmed.isEmpty || watches.contains(trimmed)
          ? watches
          : [...watches, trimmed],
    );
  }

  @override
  List<String> fromJson(Object? json) => (json as List<dynamic>).cast<String>();

  /// Removes [expression].
  Future<void> remove(String expression) => persistChange(
    (watches) => [
      for (final watch in watches)
        if (watch != expression) watch,
    ],
  );

  @override
  Object? toJson(List<String> value) => value;
}
