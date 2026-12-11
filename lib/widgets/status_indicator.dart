import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// An icon followed by an optional label, both in one color, marking a
/// status such as success, warning or error.
class StatusIndicator extends StatelessWidget {
  /// Creates an indicator drawing [icon] alone, in [color].
  const StatusIndicator({super.key, required this.icon, required this.color})
    : label = null,
      tone = null;

  /// Creates an indicator with the icon and color of [tone], then [label]
  /// when given, styled as every status text ([StatusToneStyle.toned]).
  StatusIndicator.tone(StatusTone this.tone, {super.key, this.label})
    : icon = tone.icon,
      color = tone.color;

  /// The color of the icon and text
  final Color color;

  /// The icon to display
  final IconData icon;

  /// The text label to display next to the icon; icon only when null
  final String? label;

  /// The status the indicator shows, which styles [label]; null for an
  /// icon alone.
  final StatusTone? tone;

  @override
  Widget build(BuildContext context) {
    final text = label;
    final tone = this.tone;
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.medium,
      children: [
        Icon(
          icon,
          size: AppIconSize.medium,
          color: AppTheme.readable(color, colorScheme),
        ),
        if (text != null && tone != null)
          Flexible(child: Text(text, style: tone.toned(context))),
      ],
    );
  }
}
