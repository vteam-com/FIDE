import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/quick_fix_button.dart';
import 'package:material_ui/material_ui.dart';

/// A fix offered as a button: its [label] and what [run]s it, disabled
/// while a change runs, whoever started it; one code makes under its
/// [icon], the fix glyph unless it does another job (Open in Xcode), one
/// asking the AI ([usesAi]) as an `AiButton`. The one way the findings,
/// the consoles' headers and the cards offer their fixes.
@immutable
class FixAction {
  /// Creates the fix labeled [label], calling [run].
  const FixAction(
    this.label,
    this.run, {
    this.icon = AppIcon.fix,
    this.usesAi = false,
  });

  /// The glyph of a fix code makes.
  final IconData icon;

  /// The button's label, the fix's name.
  final String label;

  /// Starts the fix.
  final VoidCallback run;

  /// Whether the fix asks the AI.
  final bool usesAi;

  /// The fix as a [QuickFixButton], for a finding's card or a console's
  /// header; disabled while [isRunning].
  Widget button({required bool isRunning}) => QuickFixButton(
    icon: icon,
    label: label,
    usesAi: usesAi,
    besideQuickFix: false,
    onPressed: isRunning ? null : run,
  );

  /// The fix as a [CompactTextButton], for a section's heading fixing
  /// several findings; disabled while [isRunning].
  Widget compactButton({required bool isRunning}) => CompactTextButton(
    icon: usesAi ? AppIcon.ai : icon,
    label: label,
    onPressed: isRunning ? null : run,
  );
}
