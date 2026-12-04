part of 'constants.dart';

/// The three corner radii of the app.
class AppRadius {
  /// Small marks: badges, inline code, color swatches.
  static const double small = 4;

  /// Every box and control: cards, sections, buttons, fields, menus,
  /// popups and pickers.
  static const double medium = 8;

  /// The floating workspace panels and dialogs.
  static const double large = 12;

  /// The corners of every box and control, [medium] all around: one
  /// shape for `OutlinedSurface`, fields, menus, buttons and fills.
  static const BorderRadius box = BorderRadius.all(Radius.circular(medium));

  const AppRadius._();
}
