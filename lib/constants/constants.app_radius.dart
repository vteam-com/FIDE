part of 'constants.dart';

/// The four corner radii of the app.
class AppRadius {
  /// Tags: statuses, scores, counts, locales, versions (`BadgeStatus`),
  /// sharper than any control, as they are never clicked.
  static const double tiny = 2;

  /// Small marks: inline code, color swatches, a gauge's bar, a
  /// splitter's handle.
  static const double small = 4;

  /// Every box and control: cards, sections, buttons, fields, menus,
  /// popups and pickers.
  static const double medium = 8;

  /// The floating workspace panels and dialogs.
  static const double large = 12;

  /// The corners of every box and control, [medium] all around: one
  /// shape for `OutlinedSurface`, fields, menus, buttons and fills.
  static const BorderRadius box = BorderRadius.all(Radius.circular(medium));

  /// The corners of a tag, [tiny] all around (`BadgeStatus`).
  static const BorderRadius tag = BorderRadius.all(Radius.circular(tiny));

  /// The corners of a small mark, [small] all around: inline code, color
  /// swatches, a gauge's bar, a splitter's handle.
  static const BorderRadius mark = BorderRadius.all(Radius.circular(small));

  /// The corner of an island, [large]: of a workspace panel, of a
  /// dialog, and of a surface beside a gap, which reads as an island's
  /// edge.
  static const Radius island = Radius.circular(large);

  /// The corners of an island, [island] all around: the workspace panels
  /// and dialogs.
  static const BorderRadius islandBox = BorderRadius.all(island);

  const AppRadius._();
}
