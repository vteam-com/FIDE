import 'package:fide/constants/app_strings.dart';

/// The sections of the Organized view, in display order, with the project
/// folders whose contents belong to each.
enum CodeCategory {
  /// Screens and pages.
  views(EditorStrings.views, ['lib/views', 'lib/screens', 'lib/pages']),

  /// Dialogs, plus any non-view file that calls `showDialog`.
  dialogs(EditorStrings.dialogs, ['lib/dialogs']),

  /// Reusable widgets.
  widgets(AppStrings.widgets, ['lib/widgets']),

  /// Services.
  services(EditorStrings.services, ['lib/services']),

  /// Providers and controllers.
  controllers(EditorStrings.controllers, ['lib/providers', 'lib/controls']),

  /// Data models.
  models(EditorStrings.models, ['lib/models', 'lib/data']),

  /// ARB translation files.
  localization(AppStrings.localization, ['lib/l10n', 'l10n']);

  /// Section title.
  final String label;

  /// Project-relative folders whose entries belong to this category.
  final List<String> directories;

  const CodeCategory(this.label, this.directories);
}
