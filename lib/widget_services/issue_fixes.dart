import 'package:fide/constants/constants.dart';
import 'package:fide/dialogs/quick_fix_prompts.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/string_review.dart';
import 'package:fide/providers/ai_request.dart';
import 'package:fide/widgets/quick_fix_icon.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// One way to fix a quality issue where the editor's caret is, offered
/// alike by the Info tab and the caret's light bulb menu: a finding's own
/// fix, one of the issue's quick fixes, or its AI action on the findings
/// there.
class IssueFix {
  const IssueFix._(
    this.label,
    this.icon,
    this._run, {
    this.finding,
    this.usesAi = false,
  });

  /// The finding it fixes alone; null for a fix of the whole issue.
  final QualityFinding? finding;

  /// Its glyph.
  final IconData icon;

  /// Its button's label, such as `Remove Parameter`.
  final String label;

  /// Whether it asks the AI, so its button is an `AiButton`.
  final bool usesAi;

  final void Function(BuildContext context, WidgetRef ref) _run;

  /// The fixes of [issue], holding only its findings at one place: each
  /// finding's own fix; else the issue's quick fixes, but the string fixes,
  /// picked string by string from its How to Fix; then its AI action on
  /// those findings, when it has one.
  static List<IssueFix> of(QualityIssue issue) {
    final own = [
      for (final finding in issue.findings)
        if (finding.fix case final fix?)
          IssueFix._(
            fix.label,
            AppIcon.fix,
            (context, ref) => applyFindingFix(context, ref, finding),
            finding: finding,
          ),
    ];
    final request = issue.fixRequest;
    return [
      ...own,
      if (own.isEmpty)
        for (final quickFix in issue.quickFixes)
          if (StringFix.of(quickFix) == null)
            IssueFix._(
              quickFix.label,
              quickFix.icon,
              (context, ref) => applyQuickFix(context, ref, quickFix),
              usesAi: quickFix.usesAi,
            ),
      if (request != null)
        IssueFix._(
          issue.aiActionLabel!,
          AppIcon.ai,
          (_ /* context */, ref) => ref.read(aiRequestsProvider).ask(request),
          usesAi: true,
        ),
    ];
  }

  /// Starts the fix, its dialogs shown over [context].
  void run(BuildContext context, WidgetRef ref) => _run(context, ref);
}
