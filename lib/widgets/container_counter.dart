import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/badge_status.dart';
import 'package:fide/widgets/clickable.dart';
import 'package:fide/widgets/optional_tooltip.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// The one count pill: a [BadgeStatus] showing [count], explained by
/// [tooltip] on hover and acting on [onTap]; neutral for a plain count of
/// items, orange with the counted thing's [icon] for a rule breach, orange
/// alone, capped at [AppMetric.badgeMaxCount], for items pending, such as
/// a tab's.
class ContainerCounter extends StatelessWidget {
  /// Creates the neutral pill counting [count] items.
  const ContainerCounter({
    super.key,
    required this.count,
    this.tooltip,
    this.onTap,
  }) : tone = StatusTone.neutral,
       icon = null,
       _isCapped = false;

  /// Creates the orange pill counting [count] pending items, shown in full
  /// up to [AppMetric.badgeMaxCount], then as `99+`, so a large count
  /// can't spread over what is beside it.
  const ContainerCounter.pending({
    super.key,
    required this.count,
    this.tooltip,
    this.onTap,
  }) : tone = StatusTone.warning,
       icon = null,
       _isCapped = true;

  /// Creates the warning pill: [count] breaches of what [icon] names,
  /// explained by [tooltip].
  const ContainerCounter.warning({
    super.key,
    required IconData this.icon,
    required this.count,
    required String this.tooltip,
    this.onTap,
  }) : tone = StatusTone.warning,
       _isCapped = false;

  /// Whether [count] shows capped at [AppMetric.badgeMaxCount].
  final bool _isCapped;

  /// The number shown.
  final int count;

  /// The glyph naming what is counted; none when null.
  final IconData? icon;

  /// Called when the pill is clicked; null when it isn't clickable.
  final VoidCallback? onTap;

  /// The pill's meaning and color.
  final StatusTone tone;

  /// What the count means, shown on hover; none when null.
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return OptionalTooltip(
      message: tooltip,
      child: Clickable(
        onTap: onTap,
        child: BadgeStatus(text: _label, color: tone.color, icon: icon),
      ),
    );
  }

  /// [count] as shown: in full, or up to [AppMetric.badgeMaxCount] then
  /// `99+` when capped.
  String get _label => _isCapped && count > AppMetric.badgeMaxCount
      ? '${AppMetric.badgeMaxCount}+'
      : '$count';
}
