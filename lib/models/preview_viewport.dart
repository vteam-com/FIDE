import 'dart:math';

import 'package:fide/models/preview_settings.dart';
import 'package:material_ui/material_ui.dart';

/// The Preview panel's view of the previews: its width, the screen's
/// pixel ratio, the panel's zoom and FIDE's brightness, which give the
/// preview host its [PreviewSettings].
@immutable
class PreviewViewport {
  /// Creates the viewport of a panel [width] wide.
  const PreviewViewport({
    required this.width,
    required this.devicePixelRatio,
    required this.zoom,
    required this.appBrightness,
  });

  /// Narrowest a preview without a width of its own lays out, however
  /// narrow the panel.
  static const double _minLayoutWidth = 120;

  /// Tallest a preview without a height of its own lays out.
  static const double _maxLayoutHeight = 640;

  /// The height of a preview that sets none and has no natural height,
  /// such as a scroll view.
  static const double _fallbackLayoutHeight = 240;

  /// Width of the panel the previews don't get: the card's frame and the
  /// list's padding.
  static const double _layoutInset = 48;

  /// Width of the panel, in logical pixels.
  final double width;

  /// Device pixels per logical pixel of the screen.
  final double devicePixelRatio;

  /// The panel's zoom.
  final double zoom;

  /// FIDE's brightness, for previews rendered in it.
  final Brightness appBrightness;

  /// The settings rendering the previews to fit this viewport, in
  /// [brightness]: [ThemeMode.system] for each preview's own, else that.
  PreviewSettings settings(ThemeMode brightness) => PreviewSettings(
    pixelRatio: devicePixelRatio * zoom,
    maxWidth: max(_minLayoutWidth, (width - _layoutInset) / zoom),
    maxHeight: _maxLayoutHeight,
    fallbackHeight: _fallbackLayoutHeight,
    brightness: switch (brightness) {
      ThemeMode.system => null,
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
    },
    fallbackBrightness: appBrightness,
  );
}
