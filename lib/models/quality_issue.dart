import 'package:fcheck/fcheck.dart' as fcheck;
import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// A problem lowering the project's quality, shown the same way wherever
/// it appears: what is wrong, the best practice that fixes it, where it
/// was found, and the request that lets the AI fix it.
///
/// Two issues saying the same are equal, so an analysis run again finding
/// the same leaves the quality as it was, and nothing showing it rebuilds.
@immutable
class QualityIssue {
  /// Creates the issue named [label].
  const QualityIssue({
    required this.label,
    this.title,
    this.tone = StatusTone.warning,
    this.guidance,
    this.findings = const [],
    this.rootPath,
    this.quickFixes = const [],
    this.aiVerb = AppStrings.fix,
    this.domain,
  });

  /// What the AI agent does to the findings, such as `Localize`; it starts
  /// the AI action's label ([aiActionLabel]) and its request
  /// ([fixRequest]); null when the issue offers no agent request.
  final String? aiVerb;

  /// The fCheck analyzer that found the issue, such as its layers check;
  /// null for an issue found by FIDE or another tool.
  final fcheck.AnalyzerDomain? domain;

  /// Where the issue was found, in order.
  final List<QualityFinding> findings;

  /// The best practice that fixes the issue, as Markdown; none when null.
  final String? guidance;

  /// What is wrong, with its count or score impact.
  final String label;

  /// The fixes FIDE applies itself, without AI.
  final List<QuickFix> quickFixes;

  /// The project folder [findings] are listed relative to.
  final String? rootPath;

  /// The kind of problem without its count or score impact, such as
  /// `Magic numbers`; [label] when null.
  final String? title;

  /// How serious the issue is.
  final StatusTone tone;

  /// The [label] of an issue of [title] costing [deduction] percent of the
  /// score, then what [found] says was found, such as
  /// `Dart analyzer: -4% (2 warnings)`.
  static String deductionLabel(String title, num deduction, String found) =>
      '$title$_titleEnd-${deduction.localized}% ($found)';

  /// What ends [title] in a [label] going on after it.
  static const String _titleEnd = ': ';

  /// What [label] tells after [title], such as `-4% (2 warnings)`; null
  /// when the label tells nothing more.
  String? get detail {
    final title = this.title;
    if (title == null) return null;
    final start = '$title$_titleEnd';
    return label.startsWith(start) ? label.substring(start.length) : null;
  }

  /// The issue's name before its [detail]: [title] when the label goes on
  /// after it, else the whole [label].
  String get heading => detail == null ? label : title ?? label;

  /// Score points [count] findings cost at [points] each, at most [max].
  static int deductionOf(int count, {required int points, required int max}) =>
      (count * points).clamp(0, max);

  /// The findings [issues] count, an issue without listed findings counting
  /// once, as a tab's badge and the overview count them.
  static int countedFindings(Iterable<QualityIssue> issues) => issues.fold(
    0,
    (sum, issue) => sum + (issue.findings.isEmpty ? 1 : issue.findings.length),
  );

  @override
  int get hashCode => Object.hash(
    label,
    title,
    tone,
    guidance,
    rootPath,
    aiVerb,
    domain,
    Object.hashAll(quickFixes),
    findings.length,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QualityIssue &&
          other.label == label &&
          other.title == title &&
          other.tone == tone &&
          other.guidance == guidance &&
          other.rootPath == rootPath &&
          other.aiVerb == aiVerb &&
          other.domain == domain &&
          listEquals(other.quickFixes, quickFixes) &&
          listEquals(other.findings, findings);

  /// The request asking the AI to fix every finding by editing the
  /// project files, following [guidance]; null when there is nothing in
  /// the code to fix.
  String? get fixRequest {
    if (findings.isEmpty || aiVerb == null) return null;
    final request = StringBuffer(
      '$aiVerb these "$label" findings by editing the project files.\n',
    );
    if (guidance case final guidance?) {
      request.writeln('Follow this best practice:\n$guidance');
    }
    request
      ..writeln()
      ..writeAll(findingLines, '\n');
    return request.toString().truncated(AppMetric.aiReviewContextChars);
  }

  /// Each finding on a line, `- lib/a.dart:12: what was found`.
  Iterable<String> get findingLines => [
    for (final finding in findings)
      '- ${_shownPlace(finding)}: ${finding.text}',
  ];

  /// The issue as text to share with another developer or an AI agent:
  /// its label, best practice and the fixes FIDE offers, then every
  /// finding at its place.
  String get shareText => [
    label,
    if (guidance case final guidance?)
      '${QualityStrings.bestPractice}:\n$guidance',
    if (quickFixes.isNotEmpty)
      [
        '${QualityStrings.fixesFideOffers}:',
        for (final fix in quickFixes) '- ${fix.label}: ${fix.purpose}',
      ].join('\n'),
    if (findings.isNotEmpty)
      [
        '${QualityStrings.findings} (${findings.length.localized}):',
        ...findingLines,
      ].join('\n'),
  ].join('\n\n');

  /// [issues] as text to share, each its [shareText], a blank line
  /// apart: what Copy Findings copies of several issues.
  static String shareTextOf(Iterable<QualityIssue> issues) =>
      issues.map((issue) => issue.shareText).join('\n\n');

  /// The issue with only [kept] of its findings, its other fields the
  /// same.
  QualityIssue withFindings(List<QualityFinding> kept) => QualityIssue(
    label: label,
    title: title,
    tone: tone,
    guidance: guidance,
    findings: kept,
    rootPath: rootPath,
    quickFixes: quickFixes,
    aiVerb: aiVerb,
  );

  /// The label of the action sending [fixRequest], such as
  /// `Localize with AI`.
  String? get aiActionLabel =>
      aiVerb == null ? null : QualityStrings.aiVerbWithAi(aiVerb);

  /// Whether there is more to show than [label]: guidance, findings or
  /// quick fixes.
  bool get hasDetails =>
      guidance != null || findings.isNotEmpty || quickFixes.isNotEmpty;

  /// What [finding] is, prefixed with the kind of problem, such as
  /// `Magic numbers: 42`.
  String describe(QualityFinding finding) =>
      '${title ?? label}: ${finding.text}';

  /// Where [finding] is, `lib/a.dart:12`, its path as [shownPath] gives.
  String _shownPlace(QualityFinding finding) => switch (rootPath) {
    final root? => finding.location.shownIn(root),
    null => '${finding.location}',
  };

  /// The path of [finding], relative to [rootPath] when given.
  String shownPath(QualityFinding finding) {
    final root = rootPath;
    return root == null
        ? finding.location.path
        : p.relative(finding.location.path, from: root);
  }
}
