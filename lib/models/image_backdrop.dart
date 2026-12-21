import 'package:fide/constants/app_strings.dart';

/// What an image preview is drawn on, chosen to reveal its defects: stray
/// semi-transparent pixels, halos, or edges lost against a light or dark
/// background. Values are in display order.
enum ImageBackdrop {
  /// A checkerboard, showing which pixels are transparent.
  transparent(EditorStrings.transparent),

  /// Plain black, revealing light fringes.
  black(EditorStrings.black),

  /// Plain white, revealing dark fringes.
  white(EditorStrings.white),

  /// Soft spots of unrelated hues blended together, revealing partial
  /// transparency of any color.
  blend(EditorStrings.blend);

  const ImageBackdrop(this.label);

  /// Name shown in the backdrop picker.
  final String label;
}
