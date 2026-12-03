part of 'constants.dart';

/// Standard icon sizes: three steps for the UI, plus the logos and the
/// empty state's illustration.
class AppIconSize {
  /// Inline with caption text: compact buttons, tab labels, dots.
  static const double small = 12;

  /// The default: rows, buttons, fields and section headers.
  static const double medium = 16;

  /// Prominent glyphs: the strip atop each panel, messages, steps.
  static const double large = 20;

  /// The project's app icon leading a compact `ProjectHeader`, about as
  /// tall as its title and a subtitle line.
  static const double headerLogo = 32;

  /// The illustration of an empty or error state.
  static const double emptyState = 48;

  /// Icons in the strip atop each panel: the side panels' tabs and the
  /// editor header's buttons, so they read alike.
  static const double panelHeader = large;

  const AppIconSize._();
}
