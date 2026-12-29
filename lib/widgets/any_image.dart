import 'dart:io';
import 'dart:typed_data';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/services/fpaint_images.dart';
import 'package:fide/widgets/any_image.styled_svg_loader.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/fpaint_image.dart';
import 'package:fide/widgets/pixel_image.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// An image of any supported format, vector (SVG) or raster, fitted inside
/// its box; a decoding failure shows an error state instead. fPaint decodes
/// every format it reads, layered ones (ORA, PSD, TIFF) composited;
/// `flutter_svg` draws SVG, and Flutter decodes the rest (GIF, BMP, ICO).
class AnyImage extends StatelessWidget {
  /// Creates the image read from the file at [path].
  const AnyImage.file(this.path, {super.key}) : bytes = null;

  /// Creates the image decoded from [bytes], of the format [path] names.
  const AnyImage.memory(Uint8List this.bytes, {super.key, required this.path});

  /// The encoded image; null when read from the file at [path].
  final Uint8List? bytes;

  /// The image file, naming its format.
  final String path;

  @override
  Widget build(BuildContext context) {
    final bytes = this.bytes;
    // Drawn once its style sheet is inlined
    if (FileTypeUtils.isSvg(path)) {
      return SvgPicture(
        bytes != null
            ? StyledSvgLoader.memory(bytes)
            : StyledSvgLoader.file(File(path)),
        fit: BoxFit.contain,
        errorBuilder: (context, _, _) => _error(context),
      );
    }
    return PixelImage(
      FPaintImages.canDecode(path) ? _painted(bytes) : _flutterDecoded(bytes),
      errorBuilder: _error,
    );
  }

  /// Shown in place of an image that can't be decoded.
  Widget _error(BuildContext _) {
    return const EmptyState.error(
      title: EditorStrings.failedToLoadImage,
      message: EditorStrings.theImageFileMayBe,
    );
  }

  /// The image Flutter decodes, from [bytes] when given.
  ImageProvider _flutterDecoded(Uint8List? bytes) =>
      bytes != null ? MemoryImage(bytes) : FileImage(File(path));

  /// The image fPaint decodes, from [bytes] when given.
  ImageProvider _painted(Uint8List? bytes) => bytes != null
      ? FPaintImage.memory(bytes, path: path)
      : FPaintImage.file(path);
}
