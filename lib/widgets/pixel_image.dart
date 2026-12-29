import 'package:fide/providers/open_documents_notifier.dart';
import 'package:fide/widgets/fpaint_image.dart';
import 'package:fide/widgets/pixel_raw_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A raster image fitted inside its box, drawn as macOS Preview draws one:
/// each image pixel a sharp square once enlarged on screen (an icon, a
/// zoomed-in image), smoothed only when shrunk. The on-screen scale counts
/// the box's fit, every zoom above it and the display's pixel ratio. An
/// image file is loaded again once FIDE wrote assets, such as an icon fix
/// rewriting it in place.
class PixelImage extends ConsumerStatefulWidget {
  /// Creates the image [image] loads, [width] by [height] when given.
  const PixelImage(
    this.image, {
    super.key,
    this.width,
    this.height,
    this.errorBuilder,
  });

  /// Shown in place of an image that fails to load; nothing when null.
  final WidgetBuilder? errorBuilder;

  /// Height of the box; the image's when null.
  final double? height;

  /// Loads the image.
  final ImageProvider image;

  /// Width of the box; the image's when null.
  final double? width;

  @override
  ConsumerState<PixelImage> createState() => _PixelImageState();
}

class _PixelImageState extends ConsumerState<PixelImage> {
  /// Why the image failed to load; null when it didn't.
  Object? _error;

  /// The last frame loaded; null while loading.
  ImageInfo? _info;
  late final ImageStreamListener _listener = ImageStreamListener(
    _onFrame,
    onError: (error, _) => setState(() => _error = error),
  );

  /// The stream the image loads from.
  ImageStream? _stream;
  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _info?.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(PixelImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) _resolve();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(savedAssetsRevisionProvider, (_, _) => _reloadFile());
    if (_error != null) {
      return widget.errorBuilder?.call(context) ?? const SizedBox();
    }
    final info = _info;
    return PixelRawImage(
      image: info?.image,
      scale: info?.scale ?? PixelRawImage.unitScale,
      width: widget.width,
      height: widget.height,
    );
  }

  /// Shows [info], a new frame of the image.
  void _onFrame(ImageInfo info, bool _) {
    setState(() {
      _info?.dispose();
      _info = info;
    });
  }

  /// Whether [image] loads from a file, which may be rewritten in place,
  /// rather than from bytes that never change.
  static bool _isFile(ImageProvider image) => switch (image) {
    FileImage() => true,
    FPaintImage(:final bytes) => bytes == null,
    ResizeImage(:final imageProvider) => _isFile(imageProvider),
    _ => false,
  };

  /// Loads the image file again: Flutter knows it by its path alone, so
  /// one rewritten in place would keep showing its old pixels.
  Future<void> _reloadFile() async {
    final image = widget.image;
    if (!_isFile(image)) return;
    await image.evict(configuration: createLocalImageConfiguration(context));
    if (mounted) setState(_resolve);
  }

  /// Listens to the stream of [PixelImage.image], forgetting the previous
  /// image's frame and error.
  void _resolve() {
    final stream = widget.image.resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _info?.dispose();
    _info = null;
    _error = null;
    _stream = stream..addListener(_listener);
  }
}
