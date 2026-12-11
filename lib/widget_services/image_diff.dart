import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/byte_size.dart';
import 'package:fide/models/image_diff_mode.dart';
import 'package:fide/models/image_diff_result.dart';
import 'package:fide/providers/image_providers.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:fide/widget_services/image_backdrop_buttons.dart';
import 'package:fide/widgets/any_image.dart';
import 'package:fide/widgets/canvas_controller.dart';
import 'package:fide/widgets/choice_buttons.dart';
import 'package:fide/widgets/compact_slider.dart';
import 'package:fide/widgets/empty_state.dart';
import 'package:fide/widgets/image_canvas.dart';
import 'package:fide/widgets/image_diff_mode_icon.dart';
import 'package:fide/widgets/pane_divider.dart';
import 'package:fide/widgets/pixel_image.dart';
import 'package:fide/widgets/viewer_toolbar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Compares the committed and modified versions of an image under a strip
/// picking the [ImageDiffMode], the backdrop and, in Swipe and Onion
/// modes, how far the modified image is revealed; both versions share one
/// zoom and pan.
class ImageDiff extends ConsumerStatefulWidget {
  /// Creates the diff of the image at [path]: [oldBytes] as committed, or
  /// null when it isn't in HEAD, against [newBytes].
  const ImageDiff({
    super.key,
    required this.path,
    required this.oldBytes,
    required this.newBytes,
  });

  /// The modified image, encoded.
  final Uint8List newBytes;

  /// The committed image, encoded; null for a file not in HEAD.
  final Uint8List? oldBytes;

  /// The image file, naming its format.
  final String path;

  @override
  ConsumerState<ImageDiff> createState() => _ImageDiffState();
}

class _ImageDiffState extends ConsumerState<ImageDiff> {
  /// Zoom and pan shared by every canvas of the diff.
  final CanvasController _transformation = CanvasController();

  /// How the two versions are shown.
  ImageDiffMode _mode = ImageDiffMode.twoUp;

  /// Share of the width left of the Swipe divider, showing the modified
  /// image.
  double _swipe = AppOpacity.imageDiffHalfway;

  /// Opacity of the modified image in Onion mode.
  double _onion = AppOpacity.imageDiffHalfway;

  /// The pixel comparison, once made; null before, or when the images
  /// can't be compared (vector images, or no committed version).
  ImageDiffResult? _comparison;

  /// The changed pixels of [_comparison], drawn in Difference mode.
  ui.Image? _mask;

  /// Bumped by each [_compare], so a slower, older comparison finishing
  /// after a newer one is dropped.
  int _compareGeneration = 0;

  @override
  void initState() {
    super.initState();
    _compare();
  }

  @override
  void didUpdateWidget(ImageDiff oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path ||
        oldWidget.oldBytes != widget.oldBytes ||
        oldWidget.newBytes != widget.newBytes) {
      _transformation.value = Matrix4.identity();
      _compare();
    }
  }

  @override
  void dispose() {
    _transformation.dispose();
    _mask?.dispose();
    super.dispose();
  }

  /// The modes the images allow: Swipe and Onion need a committed version,
  /// Difference a pixel comparison.
  List<ImageDiffMode> get _modes => [
    ImageDiffMode.twoUp,
    if (widget.oldBytes != null) ...[ImageDiffMode.swipe, ImageDiffMode.onion],
    if (_mask != null) ImageDiffMode.difference,
  ];

  /// Compares the two versions pixel by pixel on another isolate, then
  /// decodes the changed-pixel mask for Difference mode.
  Future<void> _compare() async {
    final generation = ++_compareGeneration;
    bool isCurrent() => mounted && generation == _compareGeneration;
    _mask?.dispose();
    _mask = null;
    _comparison = null;
    final oldBytes = widget.oldBytes;
    if (oldBytes == null) return;
    final comparison = await ref
        .read(imageDifferProvider)
        .compare(oldBytes, widget.newBytes);
    if (!isCurrent() || comparison == null) return;
    final mask = await _decodeMask(comparison);
    if (!isCurrent()) {
      mask.dispose();
      return;
    }
    setState(() {
      _comparison = comparison;
      _mask = mask;
    });
  }

  /// The mask of [comparison] as a drawable image.
  static Future<ui.Image> _decodeMask(ImageDiffResult comparison) async {
    final decoded = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      comparison.mask,
      comparison.width,
      comparison.height,
      ui.PixelFormat.rgba8888,
      decoded.complete,
    );
    return decoded.future;
  }

  @override
  Widget build(BuildContext context) {
    final modes = _modes;
    final mode = modes.contains(_mode) ? _mode : ImageDiffMode.twoUp;
    return Column(
      children: [
        ViewerToolbar(
          leading: [
            ChoiceButtons(
              values: modes,
              selected: mode,
              icon: (mode) => Icon(mode.icon),
              label: (mode) => mode.label,
              onSelected: (mode) => setState(() => _mode = mode),
            ),
            const ImageBackdropButtons(),
            if (mode == ImageDiffMode.swipe)
              CompactSlider(
                value: _swipe,
                onChanged: (value) => setState(() => _swipe = value),
              ),
            if (mode == ImageDiffMode.onion)
              CompactSlider(
                value: _onion,
                onChanged: (value) => setState(() => _onion = value),
              ),
          ],
          trailing: [ImageCanvas.zoomButtons(_transformation)],
        ),
        Expanded(child: _buildMode(mode)),
      ],
    );
  }

  /// The body of [mode].
  Widget _buildMode(ImageDiffMode mode) {
    final oldBytes = widget.oldBytes;
    final newImage = AnyImage.memory(widget.newBytes, path: widget.path);
    if (mode == ImageDiffMode.twoUp || oldBytes == null) {
      return Row(
        children: [
          Expanded(
            child: _buildSide(
              AppStrings.original,
              oldBytes,
              _comparison?.oldSize,
              oldBytes == null
                  ? const EmptyState(message: 'Not in HEAD')
                  : AnyImage.memory(oldBytes, path: widget.path),
            ),
          ),
          const PaneDivider(),
          Expanded(
            child: _buildSide(
              AppStrings.modified,
              widget.newBytes,
              _comparison?.newSize,
              newImage,
            ),
          ),
        ],
      );
    }
    final oldImage = AnyImage.memory(oldBytes, path: widget.path);
    return switch (mode) {
      ImageDiffMode.twoUp => throw StateError('handled above'),
      ImageDiffMode.swipe => _buildCanvas(
        Stack(
          alignment: Alignment.center,
          children: [
            oldImage,
            ClipRect(clipper: _LeftShareClipper(_swipe), child: newImage),
            Positioned.fill(
              child: Align(
                alignment: Alignment.lerp(
                  Alignment.centerLeft,
                  Alignment.centerRight,
                  _swipe,
                )!,
                child: SizedBox(
                  width: AppBorderWidth.thin,
                  child: ColoredBox(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      ImageDiffMode.onion => _buildCanvas(
        Stack(
          alignment: Alignment.center,
          children: [
            oldImage,
            Opacity(opacity: _onion, child: newImage),
          ],
        ),
      ),
      ImageDiffMode.difference => Column(
        children: [
          Expanded(
            child: _buildCanvas(
              Stack(
                alignment: Alignment.center,
                children: [
                  Opacity(opacity: AppOpacity.imageDiffBase, child: newImage),
                  PixelRawImage(image: _mask),
                ],
              ),
            ),
          ),
          _buildCaption(
            // A share as a whole percent, as the zoom label shows one
            '${AppZoom.label(_comparison!.changedShare)} of pixels changed',
          ),
        ],
      ),
    };
  }

  /// One side of 2-up: [image] on its canvas, captioned with its [label],
  /// pixel [size] and byte count.
  Widget _buildSide(
    String label,
    Uint8List? bytes,
    ({int width, int height})? size,
    Widget image,
  ) {
    return Column(
      children: [
        Expanded(child: _buildCanvas(image)),
        _buildCaption(
          [
            label,
            if (size != null) '${size.width} × ${size.height} px',
            if (bytes != null) bytes.length.readableSize,
          ].join(AppStrings.factSeparator),
        ),
      ],
    );
  }

  /// [child] on the chosen backdrop, zoomed and panned with every other
  /// canvas.
  Widget _buildCanvas(Widget child) {
    return ImageCanvas(
      controller: _transformation,
      backdrop: ref.watch(imageBackdropProvider),
      child: child,
    );
  }

  /// The line of facts under a canvas.
  Widget _buildCaption(String text) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.medium),
      child: Text(text, style: AppTextStyle.secondary(context)),
    );
  }
}

/// Clips to the left [share] of the box, for the Swipe mode's reveal.
class _LeftShareClipper extends CustomClipper<Rect> {
  const _LeftShareClipper(this.share);

  /// Share of the width kept, from 0 to 1.
  final double share;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * share, size.height);

  @override
  bool shouldReclip(_LeftShareClipper oldClipper) => oldClipper.share != share;
}
