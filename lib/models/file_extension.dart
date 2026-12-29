import 'package:path/path.dart' as p;

/// The lowercase extension of [filePath]'s file name, without its dot:
/// the text after the name's last dot, empty when the name has none
/// (`Makefile`, or `/a.b/Makefile`, whose folder's dot doesn't count).
/// A dotfile with no other dot is typed by its name, so `.gitignore`
/// gives `gitignore`.
String fileExtensionOf(String filePath) {
  final name = p.basename(filePath);
  final extension = name.lastIndexOf('.') == 0 ? name : p.extension(name);
  return extension.isEmpty ? '' : extension.substring(1).toLowerCase();
}

/// Whether [filePath] names Dart source, by its extension.
bool isDartPath(String filePath) =>
    fileExtensionOf(filePath) == FileExtension.dart;

/// The file extensions FIDE names in more than one place, lowercase and
/// without their dot, as [fileExtensionOf] gives them: the one registry
/// `AssetKind` groups assets by and `FileTypeUtils` opens files by.
abstract final class FileExtension {
  /// Dart source.
  static const String dart = 'dart';

  /// A Flutter localization file, JSON inside.
  static const String arb = 'arb';

  /// JSON data.
  static const String json = 'json';

  /// YAML data.
  static const String yaml = 'yaml';

  /// YAML data, short form.
  static const String yml = 'yml';

  /// Comma-separated values.
  static const String csv = 'csv';

  /// Plain text.
  static const String txt = 'txt';

  /// XML data.
  static const String xml = 'xml';

  /// Markdown.
  static const String md = 'md';

  /// Markdown, long form.
  static const String markdown = 'markdown';

  /// PNG image.
  static const String png = 'png';

  /// JPEG image.
  static const String jpg = 'jpg';

  /// JPEG image, long form.
  static const String jpeg = 'jpeg';

  /// WebP image.
  static const String webp = 'webp';

  /// GIF image.
  static const String gif = 'gif';

  /// Bitmap image.
  static const String bmp = 'bmp';

  /// Vector image.
  static const String svg = 'svg';

  /// TIFF image.
  static const String tif = 'tif';

  /// TIFF image, long form.
  static const String tiff = 'tiff';

  /// HEIC image, which only macOS has a codec for.
  static const String heic = 'heic';

  /// AVIF image, which only macOS has a codec for.
  static const String avif = 'avif';

  /// OpenRaster image, with its layers.
  static const String ora = 'ora';

  /// Photoshop image, with its layers.
  static const String psd = 'psd';

  /// Windows icon.
  static const String ico = 'ico';

  /// TrueType font.
  static const String ttf = 'ttf';

  /// OpenType font.
  static const String otf = 'otf';

  /// TrueType font collection.
  static const String ttc = 'ttc';

  /// Compressed web font.
  static const String woff = 'woff';

  /// Compressed web font, second version.
  static const String woff2 = 'woff2';

  /// MP3 sound.
  static const String mp3 = 'mp3';

  /// WAV sound.
  static const String wav = 'wav';

  /// Ogg sound.
  static const String ogg = 'ogg';

  /// MPEG-4 sound.
  static const String m4a = 'm4a';

  /// AAC sound.
  static const String aac = 'aac';

  /// FLAC sound.
  static const String flac = 'flac';

  /// Android package, built by `flutter build apk`.
  static const String apk = 'apk';

  /// Android App Bundle, built by `flutter build appbundle`.
  static const String aab = 'aab';

  /// iOS archive, built by `flutter build ipa`.
  static const String ipa = 'ipa';

  /// Apple app bundle, a folder: an iOS or macOS app built.
  static const String app = 'app';
}
