import 'package:fide/constants/constants.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/theme/app_theme.dart';
import 'package:fide/widgets/status_tone_style.dart';
import 'package:material_ui/material_ui.dart';

/// The filled button for the main action of a card, dialog or screen; pair
/// it with `SecondaryButton` for the other choices.
///
/// A [destructive] button is drawn in the error color; a task the button
/// starts shows its progress on a `TaskButton` instead.
class PrimaryButton extends StatelessWidget {
  /// Creates a button labelled [label].
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.destructive = false,
  });

  /// Whether the action deletes or discards something.
  final bool destructive;

  /// Glyph before [label]; none when null.
  final IconData? icon;

  /// Button text.
  final String label;

  /// Called on press; the button is disabled when null.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final style = destructive
        ? FilledButton.styleFrom(
            backgroundColor: StatusTone.error.color,
            foregroundColor: AppTheme.onFill(StatusTone.error.color),
          )
        : null;
    final icon = this.icon;
    if (icon == null) {
      return FilledButton(
        onPressed: onPressed,
        style: style,
        child: Text(label),
      );
    }
    return FilledButton.icon(
      onPressed: onPressed,
      style: style,
      icon: Icon(icon, size: AppIconSize.medium),
      label: Text(label),
    );
  }
}
