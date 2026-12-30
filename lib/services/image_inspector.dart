import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fcheck/fcheck.dart' show AppIconFileInfo;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/file_stamp.dart';
import 'package:fide/models/image_details.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/svg_size.dart';
import 'package:fide/models/wcag_color.dart';
import 'package:fide/services/file_type_utils.dart';
import 'package:fide/services/fpaint_images.dart';
import 'package:image/image.dart' as img;

/// Reads an image file's [ImageDetails]: raster formats are decoded with
/// the `image` package, those it doesn't know (ORA, HEIC, AVIF) with fPaint,
/// SVG files read as text.
class ImageInspector {
  /// Creates a stateless inspector.
  const ImageInspector();

  /// Dominant colors listed.
  static const int maxDominantColors = 5;

  /// Pixels sampled at most to find the dominant colors.
  static const int _maxSamples = 65536;

  /// Bits dropped from each channel to group similar colors.
  static const int _colorBucketShift = 4;

  /// Bits per channel kept in a color bucket key.
  static const int _bucketBits = 8 - _colorBucketShift;

  /// Shift of the red bucket bits in a color bucket key.
  static const int _redBucketShift = 2 * _bucketBits;

  /// Channels of an image without transparency.
  static const int _rgbChannels = 3;

  /// Color modes by number of channels.
  static const Map<int, String> _channelModes = {
    1: RunStrings.gray,
    2: RunStrings.grayAlpha,
    _rgbChannels: 'RGB',
    4: 'RGBA',
  };

  /// Channel counts that include alpha.
  static const Set<int> _alphaChannelCounts = {2, 4};

  /// Indexes of red, green and blue in a list of channels.
  static const int _red = 0;
  static const int _green = 1;
  static const int _blue = 2;

  /// Decimals of a PNG gamma.
  static const int _gammaDecimals = 2;

  /// Converts PNG pixels per meter to dots per inch.
  static const double _inchesPerMeter = 0.0254;

  /// Any XML element start, to count an SVG's elements.
  static final RegExp _svgElement = RegExp(r'<[a-zA-Z]');

  /// A hexadecimal color in an SVG, such as `#1e78c8`.
  static final RegExp _svgHexColor = RegExp(
    r'#([0-9a-fA-F]{6}|[0-9a-fA-F]{3})\b',
  );

  /// An ICO directory entry's size byte of zero means this many pixels.
  static const int _icoZeroSize = 256;

  /// The details of the image at [path], read off the UI thread.
  ///
  /// Throws [FileSystemException] when the file can't be read and
  /// [FormatException] when it isn't an image FIDE can read.
  Future<ImageDetails> inspect(String path) => FPaintImages.isOnlyReaderOf(path)
      ? _inspectWithFPaint(path)
      : Isolate.run(() {
          final file = File(path);
          final bytes = file.readAsBytesSync();
          final modified = file.lastModifiedSync();
          return FileTypeUtils.isSvg(path)
              ? _svg(String.fromCharCodes(bytes), bytes.length, modified)
              : _raster(file, bytes, modified);
        });

  /// The details of the image at [path], decoded with fPaint, which needs
  /// the UI thread; its colors are counted off it.
  static Future<ImageDetails> _inspectWithFPaint(String path) async {
    final file = File(path);
    final modified = await file.lastModified();
    final bytes = await file.readAsBytes();
    final fileBytes = bytes.length;
    final image = await FPaintImages.pixelsOf(bytes, path);
    return Isolate.run(
      () => _picture(
        image,
        format: fileExtensionOf(path).toUpperCase(),
        fileBytes: fileBytes,
        modified: modified,
      ),
    );
  }

  /// The details of the picture [image] shows once decoded to RGBA: told as
  /// RGB, with no alpha channel, when none of its pixels is transparent.
  static ImageDetails _picture(
    img.Image image, {
    required String format,
    required int fileBytes,
    required DateTime modified,
  }) {
    final colors = _sampleColors(image);
    final isOpaque = colors.transparentShare == 0;
    return ImageDetails(
      format: format,
      fileBytes: fileBytes,
      modified: modified,
      width: image.width,
      height: image.height,
      colorMode: _channelModes[isOpaque ? _rgbChannels : image.numChannels],
      transparentShare: isOpaque ? null : colors.transparentShare,
      dominantColors: colors.dominant,
    );
  }

  /// Whether [details], read from the image at [path], still describe it:
  /// its date and size on disk are the same; false when it can't be read.
  Future<bool> isCurrent(String path, ImageDetails details) async {
    final stat = await File(path).stat();
    return stat.type != FileSystemEntityType.notFound &&
        stat.stamp == (modified: details.modified, size: details.fileBytes);
  }

  /// The [size]-pixel image embedded in the ICO file at [path] as PNG,
  /// decoded off the UI thread; null when the file holds none or can't
  /// be read.
  Future<Uint8List?> icoFrame(String path, int size) => Isolate.run(() {
    try {
      final decoder = img.IcoDecoder();
      final info = decoder.startDecode(File(path).readAsBytesSync());
      if (info is! img.IcoInfo) return null;
      for (var i = 0; i < info.images.length; i++) {
        final width = info.images[i].width;
        if ((width == 0 ? _icoZeroSize : width) != size) continue;
        final frame = decoder.decodeFrame(i);
        return frame == null ? null : img.encodePng(frame);
      }
    } on FileSystemException {
      return null;
    }
    return null;
  });

  /// The details of the raster image in [bytes].
  static ImageDetails _raster(File file, Uint8List bytes, DateTime modified) {
    final decoder = img.findDecoderForData(bytes);
    final image = decoder?.decode(bytes);
    if (decoder == null || image == null) {
      throw const FormatException(RunStrings.notAnImageFideCan);
    }
    final format = img.findFormatForData(bytes);
    final palette = image.palette;
    final hasAlpha = _alphaChannelCounts.contains(image.numChannels);
    final colors = _sampleColors(image);
    return ImageDetails(
      format: format.name.toUpperCase(),
      fileBytes: bytes.length,
      modified: modified,
      width: image.width,
      height: image.height,
      colorMode: palette != null
          ? RunStrings.indexedNumColorsColors(palette.numColors)
          : _channelModes[image.numChannels] ??
                image.numChannels.count(AppStrings.channelNoun),
      bitsPerChannel: image.bitsPerChannel,
      frames: image.numFrames,
      transparentShare:
          hasAlpha || _alphaChannelCounts.contains(palette?.numChannels)
          ? colors.transparentShare
          : null,
      dominantColors: colors.dominant,
      formatDetails: {
        ..._pngDetails(decoder),
        ..._icoDetails(decoder, file),
        ..._exifDetails(image),
      },
    );
  }

  /// Every [stride]-th pixel of [image], row by row, so at most about
  /// [_maxSamples]; read by index rather than walking every pixel.
  static Iterable<img.Pixel> _samples(img.Image image) sync* {
    final width = image.width;
    final count = width * image.height;
    final stride = (count / _maxSamples).ceil();
    for (var index = 0; index < count; index += stride) {
      yield image.getPixel(index % width, index ~/ width);
    }
  }

  /// In one pass over [image]'s sampled pixels: the share that is not
  /// fully opaque, and the [maxDominantColors] commonest colors of the
  /// visible ones, similar colors grouped and averaged.
  static ({double transparentShare, List<DominantColor> dominant})
  _sampleColors(img.Image image) {
    var total = 0;
    var transparent = 0;
    final counts = <int, int>{};
    final sums = <int, List<int>>{};
    var visible = 0;
    for (final pixel in _samples(image)) {
      total++;
      final alpha = pixel.aNormalized;
      if (alpha < 1) transparent++;
      if (alpha == 0) continue;
      final r = (pixel.rNormalized * AppMetric.colorChannelMax).round();
      final g = (pixel.gNormalized * AppMetric.colorChannelMax).round();
      final b = (pixel.bNormalized * AppMetric.colorChannelMax).round();
      final key =
          (r >> _colorBucketShift) << _redBucketShift |
          (g >> _colorBucketShift) << _bucketBits |
          b >> _colorBucketShift;
      counts.update(key, (count) => count + 1, ifAbsent: () => 1);
      final sum = sums.putIfAbsent(key, () => [0, 0, 0]);
      sum[_red] += r;
      sum[_green] += g;
      sum[_blue] += b;
      visible++;
    }
    return (
      transparentShare: total == 0 ? 0 : transparent / total,
      dominant: [
        for (final key in _commonest(counts))
          (
            argb: _argb([
              for (final channel in sums[key]!) channel ~/ counts[key]!,
            ]),
            share: counts[key]! / visible,
          ),
      ],
    );
  }

  /// The [maxDominantColors] colors [counts] counts most, the commonest
  /// first.
  static Iterable<int> _commonest(Map<int, int> counts) =>
      (counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!)))
          .take(maxDominantColors);

  /// The opaque color of red, green and blue [channels].
  static int _argb(List<int> channels) => WcagColor.fromChannels(
    WcagColor.channelMax,
    channels[_red],
    channels[_green],
    channels[_blue],
  ).argb;

  /// PNG-only facts: bit depth layout, interlacing, resolution, gamma and
  /// text chunks.
  static Map<String, String> _pngDetails(img.Decoder decoder) {
    if (decoder is! img.PngDecoder) return const {};
    final info = decoder.info;
    final dimensions = info.pixelDimensions;
    return {
      RunStrings.interlaced: info.interlaceMethod == 0
          ? RunStrings.no
          : 'Adam7',
      if (dimensions != null &&
          dimensions.unitSpecifier == img.PngPhysicalPixelDimensions.unitMeter)
        RunStrings.resolution: RunStrings.valueDpi(
          (dimensions.xPxPerUnit * _inchesPerMeter).round(),
        ),
      RunStrings.gamma: ?info.gamma?.toStringAsFixed(_gammaDecimals),
      if (info.iccpName.isNotEmpty) RunStrings.colorProfile: info.iccpName,
      if (info.isAnimated)
        RunStrings.loops: info.repeat == 0
            ? RunStrings.forever
            : '${info.repeat}',
      for (final MapEntry(:key, :value) in info.textData.entries) key: value,
    };
  }

  /// ICO-only facts: the sizes [file] holds.
  static Map<String, String> _icoDetails(img.Decoder decoder, File file) {
    if (decoder is! img.IcoDecoder) return const {};
    final sizes = AppIconFileInfo.read(file)?.icoSizes ?? const <int>{};
    return {
      RunStrings.sizes: [
        for (final size in sizes.toList()..sort()) RunStrings.sizePx(size),
      ].join(', '),
    };
  }

  /// The camera, software and author EXIF data of [image], if any.
  static Map<String, String> _exifDetails(img.Image image) {
    final ifd = image.exif.imageIfd;
    final camera = [ifd.make, ifd.model].whereType<String>().join(' ').trim();
    return {
      if (camera.isNotEmpty) RunStrings.camera: camera,
      RunStrings.software: ?ifd.software,
      RunStrings.description: ?ifd.imageDescription,
      RunStrings.copyright: ?ifd.copyright,
      if (ifd.orientation case final orientation?)
        RunStrings.orientation: '$orientation',
    };
  }

  /// The details of the SVG [text], [length] bytes long: its declared size,
  /// view box, element count and the colors it names most.
  static ImageDetails _svg(String text, int length, DateTime modified) {
    final size = SvgSize.of(text);
    final counts = <int, int>{};
    for (final match in _svgHexColor.allMatches(text)) {
      final argb = WcagColor.opaqueHex(match.group(1)!).argb;
      counts.update(argb, (count) => count + 1, ifAbsent: () => 1);
    }
    final total = counts.values.fold(0, (sum, count) => sum + count);
    return ImageDetails(
      format: 'SVG',
      fileBytes: length,
      modified: modified,
      width: size.width?.round(),
      height: size.height?.round(),
      dominantColors: [
        for (final argb in _commonest(counts))
          (argb: argb, share: counts[argb]! / total),
      ],
      formatDetails: {
        RunStrings.vector: RunStrings.scalesToAnySize,
        RunStrings.viewBox: ?size.viewBox,
        RunStrings.elements: '${_svgElement.allMatches(text).length}',
      },
    );
  }
}
