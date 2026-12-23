import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Shared utility for getting file icons.
class FileIconUtils {
  /// The icon of the type of the file at [path].
  static Widget ofPath(String path, {double size = AppIconSize.medium}) =>
      getFileIcon(FileSystemItem.fromPath(path), size: size);

  /// A folder's glyph, alike in every tree, menu and drag: filled while
  /// [isOpen], outlined when closed, in [color], the primary color when
  /// null.
  static Widget folder({
    bool isOpen = true,
    Color? color,
    double size = AppIconSize.medium,
  }) => Builder(
    builder: (context) => Icon(
      isOpen ? Icons.folder : Icons.folder_outlined,
      size: size,
      color: color ?? Theme.of(context).colorScheme.primary,
    ),
  );

  /// The glyph of a folder FIDE cannot read, such as a recent project
  /// moved away or a folder the system keeps from it.
  static const IconData inaccessibleFolder = Icons.folder_off;

  /// Returns an icon widget for the provided file item and extension: a
  /// [folder] for a directory.
  static Widget getFileIcon(
    FileSystemItem item, {
    double size = AppIconSize.medium,
  }) {
    if (item.isDirectory) return folder(size: size);
    final category = FileTypeUtils.categoryOf(item.path);
    final fallback = Icon(iconOf(category), size: size);
    if (category == FileCategory.dart) {
      // A missing asset, e.g. a build cleaned under a running app, falls
      // back to the category icon
      return SvgPicture.asset(
        'assets/file_dart.svg',
        width: size,
        height: size,
        errorBuilder: (_ /*context*/, _ /*error*/, _ /*stackTrace*/) =>
            fallback,
      );
    }
    return fallback;
  }

  /// Glyph shown for [category]; [FileCategory.dart] shows the bundled Dart
  /// logo instead, falling back to this glyph.
  static IconData iconOf(FileCategory category) => switch (category) {
    FileCategory.dart => Icons.code,
    FileCategory.source => Icons.developer_mode,
    FileCategory.javascript => Icons.javascript,
    FileCategory.markup => Icons.code,
    FileCategory.stylesheet => Icons.css,
    FileCategory.data => Icons.data_object,
    FileCategory.document => Icons.text_snippet,
    FileCategory.config => Icons.build,
    FileCategory.lock => Icons.lock,
    FileCategory.script => Icons.terminal,
    FileCategory.text => Icons.article,
    FileCategory.image => Icons.image,
    FileCategory.audio => Icons.audiotrack,
    FileCategory.font => Icons.font_download,
    FileCategory.pdf => Icons.picture_as_pdf,
    FileCategory.archive => Icons.archive,
    FileCategory.other => Icons.insert_drive_file,
  };
}
