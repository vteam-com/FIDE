import 'package:fide/constants/constants.dart';
import 'package:fide/models/architecture_layout.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How the Architecture view arranges the files, persisted; see
/// [ArchitectureOrientationNotifier].
final architectureOrientationProvider =
    StateNotifierProvider<
      ArchitectureOrientationNotifier,
      ArchitectureOrientation
    >(
      (ref) => ArchitectureOrientationNotifier(
        ref.watch(sharedPreferencesProvider.future),
      ),
    );

/// The Architecture view's arrangement, file layers top down or left to
/// right, or folder layers, persisted to preferences.
class ArchitectureOrientationNotifier
    extends PersistedEnumNotifier<ArchitectureOrientation> {
  /// Starts top down, as layers of a cake; call [load] to restore the
  /// saved choice.
  ArchitectureOrientationNotifier(Future<SharedPreferences> prefs)
    : super(
        prefs,
        ArchitectureOrientation.topDown,
        PrefKeys.architectureOrientation,
        ArchitectureOrientation.values,
      );
}
