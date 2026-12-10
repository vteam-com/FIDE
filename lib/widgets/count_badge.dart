import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// An orange counter on the top end corner of [child], such as a tab icon,
/// flagging pending items, hidden while [count] is zero; and, while [dot],
/// a green dot on its bottom end corner, flagging work done and ready to
/// go, such as commits to push. The counter is a [BadgeStatus], so it
/// looks like every other badge of the app; the dot takes the success
/// color, as a glyph on the surface.
class CountBadge extends StatelessWidget {
  /// Creates a badge showing [count] and, when [dot], the dot over
  /// [child].
  const CountBadge({
    super.key,
    required this.count,
    required this.child,
    this.dot = false,
  });

  /// The dot's diameter.
  static const double _dotSize = AppSpacing.medium;

  /// Share of the badge's height lifted above [child]'s top edge, so its
  /// middle sits on that edge.
  static const double _liftShare = -0.5;

  /// The badge's own width, the shift that moves it from inside [child]'s
  /// end edge to just past it.
  static const double _widthShare = 1;

  /// The widget the badge decorates.
  final Widget child;

  /// The number shown; no badge while zero.
  final int count;

  /// Whether the green dot shows.
  final bool dot;
  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    // Always a stack, so [child] keeps its state as the count comes and goes
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (count > 0)
          // Beside the child's top end corner, overlapping it only by
          // a hair, so the glyph stays in view
          PositionedDirectional(
            top: 0,
            end: AppSpacing.micro,
            child: FractionalTranslation(
              translation: Offset(
                isRtl ? -_widthShare : _widthShare,
                _liftShare,
              ),
              child: BadgeStatus.warning(text: _label),
            ),
          ),
        if (dot)
          PositionedDirectional(
            bottom: 0,
            end: -AppSpacing.micro,
            child: Container(
              width: _dotSize,
              height: _dotSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: StatusTone.success.readableIn(
                  Theme.of(context).colorScheme,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// [count] as shown: in full up to [AppMetric.badgeMaxCount], then
  /// `99+`.
  String get _label => count > AppMetric.badgeMaxCount
      ? '${AppMetric.badgeMaxCount}+'
      : '$count';
}
