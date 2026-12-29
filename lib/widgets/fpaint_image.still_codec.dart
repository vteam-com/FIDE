part of 'fpaint_image.dart';

/// The one frame of a picture already decoded, for the image stream that
/// plays an animated image's frames alike.
class _StillCodec implements ui.Codec, ui.FrameInfo {
  /// Shows [_picture], disposed with this codec.
  _StillCodec(this._picture);

  final ui.Image _picture;

  @override
  int get frameCount => 1;

  @override
  int get repetitionCount => 0;

  @override
  Duration get duration => Duration.zero;

  /// A handle of the picture of its own, as whoever shows a frame disposes
  /// it.
  @override
  ui.Image get image => _picture.clone();

  @override
  Future<ui.FrameInfo> getNextFrame() async => this;

  @override
  void dispose() => _picture.dispose();
}
