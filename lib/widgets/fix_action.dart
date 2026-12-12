import 'package:fide/constants/constants.dart';
import 'package:fide/widgets/compact_text_button.dart';
import 'package:fide/widgets/primary_button.dart';
import 'package:material_ui/material_ui.dart';

/// A fix code makes, offered as a button under the fix glyph: its [label]
/// and what [run]s it, disabled while a change runs, whoever started it;
/// the one way the Analyzer tab's findings offer their fixes.
@immutable
class FixAction {
  /// Creates the fix labeled [label], calling [run].
  const FixAction(this.label, this.run);

  /// The button's label, the fix's name.
  final String label;

  /// Starts the fix.
  final VoidCallback run;

  /// The fix as a [PrimaryButton], for a finding's card; disabled while
  /// [isRunning].
  Widget button({required bool isRunning}) => PrimaryButton(
    icon: AppIcon.fix,
    label: label,
    onPressed: isRunning ? null : run,
  );

  /// The fix as a [CompactTextButton], for a section's heading fixing
  /// several findings; disabled while [isRunning].
  Widget compactButton({required bool isRunning}) => CompactTextButton(
    icon: AppIcon.fix,
    label: label,
    onPressed: isRunning ? null : run,
  );
}
