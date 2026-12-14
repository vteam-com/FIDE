import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/dead_parameter.dart';
import 'package:fide/models/dead_parameter_kind.dart';
import 'package:fide/models/dead_parameter_report.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/status_tone.dart';

/// The dead parameter analyzer's report as the project's quality shows
/// it: one issue listing every parameter each call gives the same value,
/// at its line. It costs no quality-score points while the analysis is
/// under evaluation.
extension DeadParameterIssues on DeadParameterReport {
  /// The kind of problem the issue names.
  static const String title = 'Dead parameters';

  /// Why dead parameters matter and what to do, as Markdown.
  static const String _guidance =
      'A parameter every call gives the same value offers a choice no one '
      'makes: each reader still wonders what else it could be, and each '
      'caller still passes or skips it. Remove it, and write its value '
      'where the function reads it.\n\n'
      'Only the project\'s own calls count: an app has no other, and a '
      'package\'s public API, which other packages call, is never judged. '
      'A test passing another value keeps the parameter, as it is a seam '
      'the test uses.\n\n'
      'End the parameter\'s line, or its function\'s, with '
      '`// ignore: fcheck_dead_parameter` to keep it.';

  /// The issue listing every dead parameter at its line; null when there
  /// is none.
  QualityIssue? issue(String rootPath) => parameters.isEmpty
      ? null
      : QualityIssue(
          label:
              '$title: ${parameters.length.count(AppStrings.parameterNoun)} '
              'every call gives the same value',
          title: title,
          tone: StatusTone.warning,
          guidance: _guidance,
          rootPath: rootPath,
          quickFixes: [if (fixes.isNotEmpty) QuickFix.removeDeadParameters],
          // Removing a parameter is code's job
          aiVerb: null,
          findings: [
            for (final parameter in parameters)
              QualityFinding(
                location: parameter.location,
                text: _describe(parameter),
                fix: parameter.fix,
              ),
          ],
        );

  /// What [parameter]'s finding says: its function and name, what it
  /// always gets, and why code can't remove it, if it can't.
  static String _describe(DeadParameter parameter) => [
    parameter.function,
    parameter.name,
    switch (parameter.kind) {
      DeadParameterKind.neverPassed => 'never passed',
      DeadParameterKind.sameValue => 'always ${parameter.value}',
    },
    parameter.callCount.count(AppStrings.callNoun),
    ?parameter.noFix,
  ].join(AppStrings.factSeparator);
}
