import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/models/action_outcome.dart';
import 'package:fide/models/shortcut_help_entry.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/widgets/compact_icon_button.dart';
import 'package:fide/widgets/header_bar.dart';
import 'package:fide/widgets/status_indicator.dart';
import 'package:material_ui/material_ui.dart';

/// Renders the editor status bar with cursor, search, and formatting controls.
class EditorScreenStatusBar extends StatelessWidget {
  /// Creates the editor status bar.
  const EditorScreenStatusBar({
    super.key,
    required this.showDiffView,
    required this.regionsExpanded,
    required this.currentLineNumber,
    required this.currentColumnNumber,
    required this.currentMatchIndex,
    required this.matchCount,
    required this.canFormat,
    required this.fileLanguage,
    this.findings,
    this.coverage,
    required this.onToggleAllRegions,
    required this.onFormatFile,
  });

  /// Whether the file can be formatted, showing Format File.
  final bool canFormat;

  /// The file's coverage from the last full test run, with its tone;
  /// none when null, for a file coverage doesn't count.
  final ({StatusTone tone, String label})? coverage;

  /// The caret's column, from 1.
  final int currentColumnNumber;

  /// The caret's line, from 1.
  final int currentLineNumber;

  /// The selected search match, from 0; shown only while [matchCount] is
  /// above 0.
  final int currentMatchIndex;

  /// The name of the file's language, at the bar's end.
  final String fileLanguage;

  /// The diagnostics on the cursor line, the Dart language server's and
  /// the quality findings, with their most severe tone; none when null.
  final ActionOutcome? findings;

  /// How many search matches the file has.
  final int matchCount;

  /// Formats the file.
  final VoidCallback onFormatFile;

  /// Folds or unfolds every region.
  final VoidCallback onToggleAllRegions;

  /// Whether every region is unfolded, so the toggle folds them.
  final bool regionsExpanded;

  /// Whether the editor shows the file's diff, which has no caret.
  final bool showDiffView;

  @override
  Widget build(BuildContext context) {
    return HeaderBar(
      isFooter: true,
      child: Row(
        children: [
          if (showDiffView)
            const Text(EditorStrings.diffView, style: AppTextStyle.caption)
          else ...[
            CompactIconButton(
              icon: regionsExpanded ? Icons.unfold_less : Icons.unfold_more,
              onPressed: onToggleAllRegions,
              tooltip: regionsExpanded
                  ? EditorStrings.collapseAllRegions
                  : EditorStrings.expandAllRegions,
            ),
            const SizedBox(width: AppSpacing.medium),
            Text(_caretFacts, style: AppTextStyle.caption),
          ],
          Expanded(child: _findingsIndicator()),
          if (canFormat)
            CompactIconButton(
              icon: Icons.format_indent_increase,
              onPressed: onFormatFile,
              tooltip: ShortcutHelpEntry.tooltip(
                AppStrings.formatFile,
                AppShortcut.formatFile,
              ),
            ),
          if (coverage case (:final tone, :final label)) ...[
            const SizedBox(width: AppSpacing.medium),
            StatusIndicator.tone(tone, label: label),
          ],
          const SizedBox(width: AppSpacing.medium),
          Text(fileLanguage, style: AppTextStyle.caption),
        ],
      ),
    );
  }

  /// The caret's place, then the selected match among the search's.
  String get _caretFacts => [
    EditorStrings.lnCurrentLineNumber(currentLineNumber),
    EditorStrings.colCurrentColumnNumber(currentColumnNumber),
    if (matchCount > 0)
      EditorStrings.valueOfMatchCount(currentMatchIndex + 1, matchCount),
  ].join(AppStrings.factSeparator);

  /// [findings] on one line, ellipsized, in full on hover; empty space
  /// when there are none.
  Widget _findingsIndicator() {
    final current = findings;
    if (current == null || showDiffView) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xLarge),
      child: StatusIndicator.tone(
        current.tone,
        label: current.message,
        isTruncated: true,
      ),
    );
  }
}
