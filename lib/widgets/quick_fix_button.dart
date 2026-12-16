import 'package:fide/widgets/ai_button.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:material_ui/material_ui.dart';

/// The button running an issue's fix wherever it is offered (the issue's
/// details, the Info tab's On This Line): an [AiButton] when the fix asks
/// the AI, secondary [besideQuickFix], so the same fix looks alike on
/// every surface; else a [PrimaryButton] with its [icon].
class QuickFixButton extends StatelessWidget {
  /// Creates the button running the fix named [label].
  const QuickFixButton({
    super.key,
    required this.icon,
    required this.label,
    required this.usesAi,
    required this.besideQuickFix,
    required this.onPressed,
  });

  /// Whether a fix code runs is offered beside it, which then leads.
  final bool besideQuickFix;

  /// The fix's glyph, when code runs it.
  final IconData icon;

  /// The fix's name.
  final String label;

  /// Runs the fix; null while it can't run.
  final VoidCallback? onPressed;

  /// Whether the fix asks the AI.
  final bool usesAi;

  @override
  Widget build(BuildContext context) => usesAi
      ? AiButton(
          label: label,
          onPressed: onPressed,
          besideQuickFix: besideQuickFix,
        )
      : PrimaryButton(icon: icon, label: label, onPressed: onPressed);
}
