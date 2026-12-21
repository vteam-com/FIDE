import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/sub_tab_view.dart';
import 'package:material_ui/material_ui.dart';

/// The views the Strings tab shows, one at a time; each value's `name` is
/// how the choice is saved.
enum StringsView implements SubTabView {
  /// The project's localization: its setup, locales, unlocalized and
  /// repeated strings, and ARB keys.
  localization(AppStrings.localization, Icons.translate),

  /// The words of the project's code and template ARB file that no known
  /// word matches.
  spelling(AppStrings.spelling, Icons.spellcheck);

  const StringsView(this.label, this.icon);

  @override
  final String label;

  @override
  final IconData icon;
}
