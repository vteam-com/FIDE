import 'package:fide/constants/constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// A small tag marking a status, a count or a short code: information,
/// never a control, so it never takes a click.
///
/// Every tag of the app looks the same: outlined, never filled, its
/// border and text in [color] made readable on the surface, as a fill is
/// what a button has; only [large] tags, the headline value of a stat
/// card or a page's version, are bigger.
class BadgeStatus extends StatelessWidget {
  /// Creates a tag showing [text] in [color].
  const BadgeStatus({
    super.key,
    required this.text,
    required this.color,
    this.icon,
    this.large = false,
  });

  /// Creates a badge with the color, and optionally the icon, of [tone].
  BadgeStatus.tone(
    StatusTone tone, {
    super.key,
    required this.text,
    bool showIcon = false,
    this.large = false,
  }) : color = tone.color,
       icon = showIcon ? tone.icon : null;

  /// Creates a success badge.
  BadgeStatus.success({
    Key? key,
    required String text,
    bool showIcon = false,
    bool large = false,
  }) : this.tone(
         StatusTone.success,
         key: key,
         text: text,
         showIcon: showIcon,
         large: large,
       );

  /// Creates a warning badge.
  BadgeStatus.warning({
    Key? key,
    required String text,
    bool showIcon = false,
    bool large = false,
  }) : this.tone(
         StatusTone.warning,
         key: key,
         text: text,
         showIcon: showIcon,
         large: large,
       );

  /// Creates an error badge.
  BadgeStatus.error({
    Key? key,
    required String text,
    bool showIcon = false,
    bool large = false,
  }) : this.tone(
         StatusTone.error,
         key: key,
         text: text,
         showIcon: showIcon,
         large: large,
       );

  /// Creates a `+count` badge for lines added in a Git diff.
  BadgeStatus.addition({Key? key, required int count})
    : this.tone(StatusTone.success, key: key, text: '+$count');

  /// Creates a `-count` badge for lines removed in a Git diff.
  BadgeStatus.deletion({Key? key, required int count})
    : this.tone(StatusTone.error, key: key, text: '-$count');

  /// Creates a `score%` badge in the tone of [StatusTone.ofScore].
  BadgeStatus.score(int score, {Key? key, bool large = false})
    : this.tone(
        StatusTone.ofScore(score),
        key: key,
        text: score.percent,
        large: large,
      );

  /// The icon's size relative to the text's, so it sits within its line.
  static const double _iconScale = 0.9;

  /// The tag's color, made readable on the surface: its outline and text.
  final Color color;

  /// Glyph before [text]; none when null.
  final IconData? icon;

  /// Whether the badge is the headline value of a card.
  final bool large;

  /// The text to display in the badge.
  final String text;
  @override
  Widget build(BuildContext context) {
    final fontSize = large ? AppFontSize.title : AppFontSize.caption;
    final textColor = AppTheme.readable(color, Theme.of(context).colorScheme);
    final icon = this.icon;
    return Container(
      padding: AppPadding.badge,
      decoration: BoxDecoration(
        border: Border.all(color: textColor),
        borderRadius: AppRadius.tag,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.micro,
        children: [
          if (icon != null)
            Icon(icon, size: fontSize * _iconScale, color: textColor),
          Text(
            text,
            textAlign: TextAlign.center,
            style: (large ? AppTextStyle.tagLarge : AppTextStyle.tag).copyWith(
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  /// How wide the tag of [text], without an icon, is at [context], for a
  /// strip deciding what it has room for.
  static double widthOf(BuildContext context, String text) =>
      AppTextStyle.widthOf(context, text, AppTextStyle.tag) +
      AppPadding.badge.horizontal +
      Border.all().dimensions.horizontal;
}
