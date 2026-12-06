import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:material_ui/material_ui.dart';

/// An orange counter on the top end corner of [child], such as a tab icon,
/// flagging pending items; hidden while [count] is zero. It is a
/// [BadgeStatus], so it looks like every other badge of the app.
class CountBadge extends StatelessWidget {
  /// Creates a badge showing [count] over [child].
  const CountBadge({super.key, required this.count, required this.child});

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
      ],
    );
  }

  /// [count] as shown: in full up to [AppMetric.badgeMaxCount], then
  /// `99+`.
  String get _label => count > AppMetric.badgeMaxCount
      ? '${AppMetric.badgeMaxCount}+'
      : '$count';
}
