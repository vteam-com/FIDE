import 'package:material_ui/material_ui.dart';

/// The views the Strings tab shows, one at a time; each value's `name` is
/// how the choice is saved.
enum StringsView {
  /// The project's localization: its setup, locales, unlocalized and
  /// repeated strings, and ARB keys.
  localization('Localization', Icons.translate),

  /// The words of the project's code and template ARB file that no known
  /// word matches.
  spelling('Spelling', Icons.spellcheck);

  const StringsView(this.label, this.icon);

  /// The view's name, as its sub tab's label.
  final String label;

  /// The view's sub tab's icon.
  final IconData icon;
}
