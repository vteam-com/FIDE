import 'package:fide/constants/data_keys.dart';
import 'package:xml/xml.dart';

/// The size an SVG declares on its root element: its `width` and
/// `height`, in pixels, else its view box's, as a viewer draws it.
class SvgSize {
  /// Creates the size of [width] by [height], declared with [viewBox].
  const SvgSize({this.width, this.height, this.viewBox});

  /// How many numbers a view box holds: min x, min y, width and height.
  static const int _viewBoxValues = 4;

  /// Index of the width in a view box.
  static const int _viewBoxWidth = 2;

  /// Index of the height in a view box.
  static const int _viewBoxHeight = 3;

  /// The unit a declared length may carry.
  static const String _pixelUnit = 'px';

  /// What separates a view box's numbers.
  static final RegExp _viewBoxSeparator = RegExp(r'[\s,]+');

  /// The declared height; null when neither the root nor its view box
  /// says.
  final double? height;

  /// The root's `viewBox` text; null when it has none.
  final String? viewBox;

  /// The declared width; null when neither the root nor its view box
  /// says.
  final double? width;

  /// The size the root of [svg] declares; nothing when [svg] isn't XML.
  static SvgSize of(String svg) {
    final XmlElement root;
    try {
      root = XmlDocument.parse(svg).rootElement;
    } on XmlException {
      // An SVG that isn't well-formed declares no size a reader trusts
      return const SvgSize();
    }
    final viewBox = root.getAttribute(DataKeys.viewBox);
    final box = viewBox?.trim().split(_viewBoxSeparator);
    double? boxed(int index) =>
        box?.length == _viewBoxValues ? _length(box![index]) : null;
    return SvgSize(
      width: _length(root.getAttribute(DataKeys.width)) ?? boxed(_viewBoxWidth),
      height:
          _length(root.getAttribute(DataKeys.height)) ?? boxed(_viewBoxHeight),
      viewBox: viewBox,
    );
  }

  /// [value], a length in pixels, `px` or not; null when it is none.
  static double? _length(String? value) =>
      value == null ? null : double.tryParse(value.replaceAll(_pixelUnit, ''));
}
