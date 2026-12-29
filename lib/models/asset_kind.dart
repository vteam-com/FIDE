import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/file_extension.dart';

/// What an asset is for, which groups it in the Organized view's Assets
/// section; values are in display order.
enum AssetKind {
  /// Pictures: photos, illustrations, backgrounds.
  images(EditorStrings.images, {
    FileExtension.png,
    FileExtension.jpg,
    FileExtension.jpeg,
    FileExtension.gif,
    FileExtension.webp,
    FileExtension.bmp,
    FileExtension.svg,
    FileExtension.tif,
    FileExtension.tiff,
    FileExtension.heic,
    FileExtension.avif,
    FileExtension.ora,
    FileExtension.psd,
  }),

  /// App icons, logos and glyphs: `.ico` files, and images in a folder or
  /// file named after icons or logos.
  icons(AppStrings.icons, {FileExtension.ico}),

  /// Font files.
  fonts(EditorStrings.fonts, {
    FileExtension.ttf,
    FileExtension.otf,
    FileExtension.ttc,
    FileExtension.woff,
    FileExtension.woff2,
  }),

  /// Rive and Lottie animations, including Lottie JSON in an animation
  /// folder.
  animations(EditorStrings.animations, {'riv', 'lottie'}),

  /// Sound effects and music.
  audio(EditorStrings.audio, {
    FileExtension.mp3,
    FileExtension.wav,
    FileExtension.ogg,
    FileExtension.m4a,
    FileExtension.aac,
    FileExtension.flac,
  }),

  /// Video clips.
  video(EditorStrings.video, {'mp4', 'mov', 'webm', 'mkv', 'avi'}),

  /// Data and text the app loads.
  data(AppStrings.data, {
    FileExtension.json,
    FileExtension.yaml,
    FileExtension.yml,
    FileExtension.csv,
    FileExtension.txt,
    FileExtension.xml,
    FileExtension.md,
  }),

  /// Anything else.
  other(EditorStrings.other, {});

  /// Group title.
  final String label;

  /// Lowercase extensions, without the dot, that belong to this kind.
  final Set<String> extensions;

  const AssetKind(this.label, this.extensions);

  /// Path parts naming icon folders or files, such as `icons/` or `logo.png`.
  static final RegExp _iconHint = RegExp(r'icon|logo', caseSensitive: false);

  /// Path parts naming animation folders, such as `lottie/`.
  static final RegExp _animationHint = RegExp(
    r'lottie|animation',
    caseSensitive: false,
  );

  /// The kind of the asset at project-relative [relativePath], read from
  /// its extension and the names of its file and folders.
  static AssetKind of(String relativePath) {
    final extension = fileExtensionOf(relativePath);
    final kind = values.firstWhere(
      (kind) => kind.extensions.contains(extension),
      orElse: () => other,
    );
    if (kind == images && _iconHint.hasMatch(relativePath)) return icons;
    if (kind == data &&
        extension == FileExtension.json &&
        _animationHint.hasMatch(relativePath)) {
      return animations;
    }
    return kind;
  }
}
