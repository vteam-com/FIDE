import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How the Architecture view draws the edges of its folder layers,
/// persisted; see [ArchitectureEdgeStyleNotifier].
final architectureEdgeStyleProvider =
    StateNotifierProvider<ArchitectureEdgeStyleNotifier, ArchitectureEdgeStyle>(
      (ref) => ArchitectureEdgeStyleNotifier(
        ref.watch(sharedPreferencesProvider.future),
      ),
    );

/// The Architecture view's elbows or curves choice, persisted to
/// preferences.
class ArchitectureEdgeStyleNotifier
    extends PersistedEnumNotifier<ArchitectureEdgeStyle> {
  /// Starts with elbows, as fCheck draws them; call [load] to restore the
  /// saved choice.
  ArchitectureEdgeStyleNotifier(Future<SharedPreferences> prefs)
    : super(
        prefs,
        ArchitectureEdgeStyle.elbows,
        PrefKeys.architectureEdgeStyle,
        ArchitectureEdgeStyle.values,
      );
}
