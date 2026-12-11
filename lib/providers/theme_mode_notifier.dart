import 'package:fide/constants/constants.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The app's theme mode, persisted; see [ThemeModeNotifier].
final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

/// The System / Light / Dark choice of the settings screen, persisted to
/// preferences.
class ThemeModeNotifier extends PersistedEnumNotifier<ThemeMode> {
  /// Starts following the system; call [load] to restore the saved choice.
  ThemeModeNotifier()
    : super(ThemeMode.system, PrefKeys.themeMode, ThemeMode.values);
}
