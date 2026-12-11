import 'package:fide/constants/constants.dart';
import 'package:fide/models/strings_view.dart';
import 'package:fide/providers/persisted_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which view the Strings tab shows, persisted; see [StringsViewNotifier].
final stringsViewProvider = NotifierProvider<StringsViewNotifier, StringsView>(
  StringsViewNotifier.new,
);

/// The Strings tab's Localization or Spelling choice, persisted to
/// preferences.
class StringsViewNotifier extends PersistedEnumNotifier<StringsView> {
  /// Starts on Localization; call [load] to restore the saved choice.
  StringsViewNotifier()
    : super(StringsView.localization, PrefKeys.stringsView, StringsView.values);
}
