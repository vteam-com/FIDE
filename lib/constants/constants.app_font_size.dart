part of 'constants.dart';

/// Standard text sizes: one small size, one body size, one title size and
/// two display sizes, far enough apart to read as distinct roles.
class AppFontSize {
  /// Badges, counters, tab labels, captions, secondary lines and console
  /// output.
  static const double caption = 11;

  /// Rows, fields, paragraphs, menus and buttons: the app's reading text.
  static const double body = 13;

  /// Section and dialog titles.
  static const double title = 16;

  /// Headline of a message screen, or a card's headline value.
  static const double headline = 24;

  /// The app's name on the welcome screen and a hero header.
  static const double display = 32;

  /// The code editor's text: content read for hours, not chrome, so a
  /// step above [body].
  static const double editor = 14;

  /// The largest sample of a font in the font viewer.
  static const double specimen = 64;

  const AppFontSize._();
}
