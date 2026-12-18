import 'dart:math' as math;

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/dart_analysis.dart_diagnostic.dart';
import 'package:fide/models/dart_analysis.printed_context.dart';
import 'package:fide/models/dart_analysis.printed_diagnostic.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
import 'package:path/path.dart' as p;

/// What `dart analyze` found in a project: compile errors, warnings and the
/// lints of its `analysis_options.yaml`, with the analyzer's own output and
/// the points they cost the quality score.
class DartAnalysis {
  /// Creates the analysis of the project at [rootPath].
  const DartAnalysis({
    required this.rootPath,
    required this.diagnostics,
    required this.output,
    this.fixableCodes = const {},
  });

  /// Reads the [output] of `dart analyze` run in [rootPath]: one
  /// `severity - path:line:column - message - code` line per diagnostic,
  /// `•` separating them in a terminal instead.
  factory DartAnalysis.parse(String output, {required String rootPath}) =>
      DartAnalysis(
        rootPath: rootPath,
        output: output,
        diagnostics: [
          for (final match in _diagnosticLine.allMatches(output))
            DartDiagnostic(
              path: p.normalize(
                p.join(rootPath, match.namedGroup(DataKeys.path)),
              ),
              line: int.parse(match.namedGroup(DataKeys.line)!),
              tone: switch (match.namedGroup('severity')) {
                DataKeys.error => StatusTone.error,
                'warning' => StatusTone.warning,
                _ => StatusTone.info,
              },
              message: match.namedGroup(DataKeys.message)!,
              code: match.namedGroup('code')!,
            ),
        ],
      );

  /// What `dart analyze` run in [rootPath] prints for [diagnostics],
  /// another analysis of the same code reported, such as the Dart language
  /// server's: its header, then one line per diagnostic, sorted as it
  /// sorts them (by severity, the most serious first, then by file, then
  /// by place), then how many it found; read back as [DartAnalysis.parse]
  /// reads its output, so both give the same analysis.
  factory DartAnalysis.printed(
    Iterable<PrintedDiagnostic> diagnostics, {
    required String rootPath,
  }) {
    final header = '$_analyzing ${p.basename(rootPath)}...';
    final sorted = [...diagnostics]..sort(_printOrder);
    final output = sorted.isEmpty
        ? '$header\n$_noIssues'
        : [
            header,
            '',
            for (final diagnostic in sorted) _printedLine(diagnostic, rootPath),
            '',
            '${sorted.length} '
                '${sorted.length.choose(_issue, _issues)} $_foundEnd',
          ].join('\n');
    return DartAnalysis.parse(output, rootPath: rootPath);
  }

  /// The word `dart analyze` heads its output with, before the folder.
  static const String _analyzing = 'Analyzing';

  /// What `dart analyze` counts, one of them.
  static const String _issue = 'issue';

  /// What `dart analyze` counts, several of them.
  static const String _issues = 'issues';

  /// What `dart analyze` ends the count of its diagnostics with.
  static const String _foundEnd = 'found.';

  /// What `dart analyze` prints when it finds nothing.
  static const String _noIssues = 'No issues found!';

  /// One diagnostic line: severity, `path:line:column`, message, code.
  static final RegExp _diagnosticLine = RegExp(
    r'^\s*(?<severity>error|warning|info) [-•] (?<path>.+?):(?<line>\d+):\d+ '
    r'[-•] (?<message>.+) [-•] (?<code>\w+)\s*$',
    multiLine: true,
  );

  /// The width `dart analyze` pads each severity's name to, right-aligned:
  /// the longest one's, `warning`.
  static final int _severityWidth = _severities.values
      .map((severity) => severity.noun.length)
      .reduce(math.max);

  /// How far `dart analyze` indents the places a diagnostic points at,
  /// under it.
  static const int _contextIndent = 11;

  /// [diagnostic] as `dart analyze` run in [rootPath] prints it:
  /// `warning - lib/a.dart:1:8 - Unused import: 'dart:io'. … - unused_import`,
  /// then a line per place it points at:
  /// `- The first definition of this name at lib/a.dart:3:5.`
  static String _printedLine(PrintedDiagnostic diagnostic, String rootPath) => [
    [
      _severities[diagnostic.tone]!.noun.padLeft(_severityWidth),
      _printedPlace(diagnostic.location, rootPath),
      diagnostic.message,
      diagnostic.code,
    ].join(' - '),
    for (final PrintedContext(:message, :location) in diagnostic.contexts)
      '${' ' * _contextIndent}- ${_withoutPeriod(message)} at '
          '${_printedPlace(location, rootPath)}.',
  ].join('\n');

  /// [message] without the period it ends with, if any, as `dart analyze`
  /// goes on after it.
  static String _withoutPeriod(String message) => message.endsWith('.')
      ? message.substring(0, message.length - '.'.length)
      : message;

  /// [location] as `dart analyze` run in [rootPath] prints it:
  /// `lib/a.dart:3:5`.
  static String _printedPlace(SourceLocation location, String rootPath) =>
      '${p.relative(location.path, from: rootPath)}:'
      '${location.line}:${location.column}';

  /// The order `dart analyze` prints diagnostics in: the most serious
  /// first, then by file, then by place in it, then by message.
  static int _printOrder(PrintedDiagnostic a, PrintedDiagnostic b) {
    final severities = _severities.keys.toList();
    for (final order in [
      severities.indexOf(a.tone) - severities.indexOf(b.tone),
      a.location.path.compareTo(b.location.path),
      a.location.line - b.location.line,
      a.location.column - b.location.column,
      a.message.compareTo(b.message),
    ]) {
      if (order != 0) return order;
    }
    return a.code.compareTo(b.code);
  }

  /// The kind of problem every issue names.
  static const String title = 'Dart analyzer';

  /// For each severity, the most serious first: what `dart analyze` calls
  /// it, the quality-score points each diagnostic costs and the most they
  /// cost together.
  static const Map<StatusTone, ({String noun, int points, int maxPoints})>
  _severities = {
    StatusTone.error: (
      noun: 'error',
      points: AppMetric.dartErrorPoints,
      maxPoints: AppMetric.dartErrorPointsMax,
    ),
    StatusTone.warning: (
      noun: 'warning',
      points: AppMetric.dartWarningPoints,
      maxPoints: AppMetric.dartWarningPointsMax,
    ),
    StatusTone.info: (
      noun: 'info',
      points: AppMetric.dartInfoPoints,
      maxPoints: AppMetric.dartInfoPointsMax,
    ),
  };

  /// How to clear the analyzer's diagnostics.
  static const String _guidance =
      '`dart analyze` reports what the Dart compiler and the lints of '
      '`analysis_options.yaml` find. Fix the errors first: the app does '
      'not build with them. Many diagnostics have an automatic fix, which '
      '`dart fix --apply` makes: apply it first, then fix the rest.';

  /// Every problem found, in the analyzer's order.
  final List<DartDiagnostic> diagnostics;

  /// What `dart analyze` printed, as it printed it.
  final String output;

  /// The analyzed project folder.
  final String rootPath;

  /// The codes of [diagnostics] `dart fix` can fix, read from its dry run;
  /// none until one ran.
  final Set<String> fixableCodes;

  /// This analysis, knowing `dart fix` can fix the diagnostics of [codes].
  DartAnalysis withFixableCodes(Set<String> codes) => DartAnalysis(
    rootPath: rootPath,
    diagnostics: diagnostics,
    output: output,
    fixableCodes: codes,
  );

  /// The codes of [diagnostics], each once.
  Set<String> get codes => {
    for (final diagnostic in diagnostics) diagnostic.code,
  };

  /// Number of compile errors found.
  int get errorCount => _found(StatusTone.error).length;

  /// Quality-score points the diagnostics cost, every severity capped.
  int get deduction =>
      _severities.keys.fold(0, (sum, tone) => sum + _deductionOf(tone));

  /// One issue per severity found, errors first, each with what it costs
  /// the score and where its diagnostics are.
  List<QualityIssue> get issues => [
    for (final MapEntry(key: tone, value: severity) in _severities.entries)
      if (_found(tone) case final found when found.isNotEmpty)
        QualityIssue(
          label: QualityIssue.deductionLabel(
            title,
            _deductionOf(tone),
            found.length.count(severity.noun),
          ),
          title: title,
          tone: tone,
          guidance: _guidance,
          rootPath: rootPath,
          quickFixes: _quickFixes(found),
          aiVerb: _aiVerb(found),
          findings: [
            for (final diagnostic in found)
              QualityFinding(
                location: diagnostic.location,
                text: '${diagnostic.message} (${diagnostic.code})',
              ),
          ],
        ),
  ];

  /// The fixes FIDE applies itself to some of [found], such as Sort
  /// Dependencies for `sort_pub_dependencies`, and Apply Dart Fixes for
  /// the codes `dart fix` fixes that no other fix claims.
  List<QuickFix> _quickFixes(List<DartDiagnostic> found) {
    final claimed = QuickFix.claimedDartCodes;
    return [
      for (final fix in QuickFix.values)
        if (found.any((diagnostic) => fix.dartCodes.contains(diagnostic.code)))
          fix,
      if (found.any(
        (diagnostic) =>
            fixableCodes.contains(diagnostic.code) &&
            !claimed.contains(diagnostic.code),
      ))
        QuickFix.applyDartFixes,
    ];
  }

  /// What the AI agent does to [found]: fix them, unless code clears
  /// every one, a quick fix or `dart fix`, as it does it faster and surely.
  String? _aiVerb(List<DartDiagnostic> found) {
    final fixed = {...QuickFix.claimedDartCodes, ...fixableCodes};
    return found.every((diagnostic) => fixed.contains(diagnostic.code))
        ? null
        : AppStrings.fix;
  }

  /// Points the diagnostics of [tone] cost, capped.
  int _deductionOf(StatusTone tone) {
    final severity = _severities[tone]!;
    return QualityIssue.deductionOf(
      _found(tone).length,
      points: severity.points,
      max: severity.maxPoints,
    );
  }

  /// The diagnostics of [tone], in the analyzer's order.
  List<DartDiagnostic> _found(StatusTone tone) => [
    for (final diagnostic in diagnostics)
      if (diagnostic.tone == tone) diagnostic,
  ];
}
