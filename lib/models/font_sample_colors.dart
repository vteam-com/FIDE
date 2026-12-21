import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/image_backdrop.dart';
import 'package:material_ui/material_ui.dart';

/// The ink and paper the font viewer draws its samples in; values are in
/// display order.
enum FontSampleColors {
  /// Black text on a white page.
  blackOnWhite(EditorStrings.blackOnWhite, Colors.black, ImageBackdrop.white),

  /// White text on a black page.
  whiteOnBlack(EditorStrings.whiteOnBlack, Colors.white, ImageBackdrop.black);

  const FontSampleColors(this.label, this.foreground, this.paper);

  /// Name shown as the choice's tooltip.
  final String label;

  /// Color of the text.
  final Color foreground;

  /// Color of the text set apart from the samples, such as their sizes:
  /// a gray dimmer than [foreground] yet readable on [paper], never
  /// [foreground] made translucent.
  Color get secondary => switch (this) {
    blackOnWhite => Colors.grey[AppShade.strong]!,
    whiteOnBlack => Colors.grey[AppShade.soft]!,
  };

  /// What the text is drawn on, one of the image viewer's plain
  /// backdrops, whose glyph also marks the choice.
  final ImageBackdrop paper;
}
