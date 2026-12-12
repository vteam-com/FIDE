import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:fide/widgets/secondary_button.dart';
import 'package:material_ui/material_ui.dart';

/// The button starting the AI, so every one looks alike: [AppIcon.ai] on a
/// [PrimaryButton], or on a [SecondaryButton] when [besideQuickFix], the
/// instant quick fix beside it being the main action.
class AiButton extends StatelessWidget {
  /// Creates the AI button labeled [label].
  const AiButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.besideQuickFix,
  });

  /// Whether a quick fix sits beside it, making it the secondary choice.
  final bool besideQuickFix;

  /// Button text, the action the AI takes.
  final String label;

  /// Called on press; the button is disabled when null.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => besideQuickFix
      ? SecondaryButton(icon: AppIcon.ai, label: label, onPressed: onPressed)
      : PrimaryButton(icon: AppIcon.ai, label: label, onPressed: onPressed);
}
