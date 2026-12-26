part of 'app_icon_fixer.dart';

/// Replaces the iOS launch images still Flutter's placeholder with the
/// master, leaving the app's own as they are.
class LaunchImageWriter {
  /// Creates a stateless writer.
  const LaunchImageWriter();

  /// Width and height the image is drawn at, in points: the launch screen
  /// centers it at its own size.
  static const int points = 128;

  /// Writes the images of [slots] that are placeholders with [writer],
  /// whose root is the project.
  void write(IconWriter writer, Iterable<LaunchImageSlot> slots) {
    for (final slot in slots) {
      if (slot.isPlaceholder) writer.png(slot.filePath, points * slot.scale);
    }
  }
}
