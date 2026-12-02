import 'package:fide/constants/constants.dart';
import 'package:fide/models/strings_view.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which view the Strings tab shows, persisted; see [StringsViewNotifier].
final stringsViewProvider =
    StateNotifierProvider<StringsViewNotifier, StringsView>(
      (ref) => StringsViewNotifier(ref.watch(sharedPreferencesProvider.future)),
    );

/// The Strings tab's Localization or Spelling choice, persisted to
/// preferences.
class StringsViewNotifier extends PersistedEnumNotifier<StringsView> {
  /// Starts on Localization; call [load] to restore the saved choice.
  StringsViewNotifier(Future<SharedPreferences> prefs)
    : super(
        prefs,
        StringsView.localization,
        PrefKeys.stringsView,
        StringsView.values,
      );
}
