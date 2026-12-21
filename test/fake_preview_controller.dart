import 'package:fide/providers/preview_controller.dart';
import 'package:material_ui/material_ui.dart';

/// A preview controller showing [shown] without scanning or running a
/// host, recording the previews toggled.
class FakePreviewController extends PreviewController {
  /// Shows [shown].
  FakePreviewController(this.shown);

  /// The state shown.
  final PreviewState shown;

  /// The label of each preview toggled, in order.
  final List<String> toggled = [];

  @override
  PreviewState build() => shown;

  @override
  void toggle(String path, String label) => toggled.add(label);

  @override
  void configure({
    required double width,
    required double devicePixelRatio,
    required double zoom,
    required Brightness appBrightness,
  }) {}
}
