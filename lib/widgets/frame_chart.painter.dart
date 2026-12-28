part of 'frame_chart.dart';

/// Paints [FrameChart]: a slot per frame the chart has room for, filled
/// from the start, each bar as tall as its frame's time, up to
/// [_budgets] times the time it has.
class _FrameChartPainter extends CustomPainter {
  _FrameChartPainter({
    required this.frames,
    required this.pickedNumber,
    required this.color,
    required this.slowColor,
    required this.pickedColor,
    required this.budgetColor,
  });

  /// How many times the time a frame has the chart's height spans.
  static const int _budgets = 2;

  /// Share of its slot a bar takes, the rest apart from the next.
  static const double _barShare = 0.75;

  /// Color of the line marking the time a frame has.
  final Color budgetColor;

  /// Color of a frame drawn in time.
  final Color color;

  /// The frames, oldest first.
  final List<AppFrame> frames;

  /// Fill behind the frame picked.
  final Color pickedColor;

  /// The number of the frame picked; null when none is.
  final int? pickedNumber;

  /// Color of a slow frame.
  final Color slowColor;

  /// The index of the frame at [x] in a chart [width] wide of [count]
  /// frames; null past the last.
  static int? frameAt(double x, double width, int count) {
    final index = (x / (width / AppMetric.performanceFramesMax)).floor();
    return index >= 0 && index < count ? index : null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / AppMetric.performanceFramesMax;
    final scale =
        size.height / (AppDuration.frameBudget.inMicroseconds * _budgets);
    final paint = Paint();
    for (final (index, frame) in frames.indexed) {
      final left = index * slot;
      if (frame.number == pickedNumber) {
        canvas.drawRect(
          Rect.fromLTWH(left, 0, slot, size.height),
          paint..color = pickedColor,
        );
      }
      final height = (frame.longest.inMicroseconds * scale).clamp(
        AppBorderWidth.thin,
        size.height,
      );
      canvas.drawRect(
        Rect.fromLTWH(left, size.height - height, slot * _barShare, height),
        paint..color = frame.isSlow ? slowColor : color,
      );
    }
    final budget = size.height - size.height / _budgets;
    canvas.drawLine(
      Offset(0, budget),
      Offset(size.width, budget),
      paint
        ..color = budgetColor
        ..strokeWidth = AppBorderWidth.thin,
    );
  }

  @override
  bool shouldRepaint(_FrameChartPainter oldDelegate) =>
      oldDelegate.frames != frames ||
      oldDelegate.pickedNumber != pickedNumber ||
      oldDelegate.color != color ||
      oldDelegate.slowColor != slowColor ||
      oldDelegate.pickedColor != pickedColor ||
      oldDelegate.budgetColor != budgetColor;
}
