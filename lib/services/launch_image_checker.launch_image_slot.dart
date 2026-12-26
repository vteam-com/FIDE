part of 'launch_image_checker.dart';

/// One image of the iOS launch image set, for screens of one scale.
class LaunchImageSlot {
  /// The image's size; null when it is missing or unreadable.
  final AppIconFileInfo? file;

  /// Project-relative path of the image, with `/` separators.
  final String filePath;

  /// Whether the image is still the placeholder `flutter create` wrote.
  final bool isPlaceholder;

  /// Pixels per point of the screens it is for, such as 2.
  final int scale;

  /// Creates the slot of the image at [filePath].
  const LaunchImageSlot({
    required this.filePath,
    required this.scale,
    required this.file,
    required this.isPlaceholder,
  });
}
