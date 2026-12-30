import 'dart:convert';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/dart_analysis.dart_diagnostic.dart';
import 'package:fide/models/file_dependencies.dart';
import 'package:fide/models/finding_kind.dart';
import 'package:fide/models/git_changes.dart';
import 'package:fide/models/grouping.dart';
import 'package:fide/models/locale_number.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/test_run_outcome.dart';
import 'package:fide/models/text_truncation.dart';

/// The text the AI agent's tools answer with for what FIDE's services
/// find, bounded, so the services return their findings as data and
/// tell the model nothing themselves.
abstract final class AgentReports {
  /// The first [limit] of [items], then `… and N more` counting the
  /// others when there are some: every list a tool answers with, bounded.
  static List<String> listed(Iterable<String> items, int limit) {
    final all = items.toList();
    return [...all.take(limit), ?moreThan(all.length, listed: limit)];
  }

  /// `… and N more`, counting the [total] items a list leaves out past
  /// the [listed] first; null when it leaves none out.
  static String? moreThan(int total, {required int listed}) =>
      total > listed ? '… and ${total - listed} more' : null;

  /// What changing the files [written], by absolute path, did: [heading],
  /// given their count (`2 files`), then the files, relative to the project
  /// at [projectPath] and sorted, at most [AppMetric.aiReferencesListed] of
  /// them, the others counted.
  static String changed(
    Iterable<String> written, {
    required String projectPath,
    required String Function(String files) heading,
  }) {
    final files = written.map(ProjectPaths(projectPath).relativeOf).toList()
      ..sort();
    return [
      heading(files.length.count(AppStrings.fileNoun)),
      ...listed(files, AppMetric.aiReferencesListed),
    ].join('\n');
  }

  /// What `dart analyze` [found] under [path], relative to the project at
  /// [projectPath]: the errors, then the warnings, then the infos, one
  /// `path:line: severity: message (code)` per line, at most
  /// [AppMetric.aiDiagnosticsListed], the others counted; a line saying
  /// so when it found none.
  static String diagnostics(
    List<DartDiagnostic> found, {
    required String projectPath,
    required String path,
  }) {
    if (found.isEmpty) return 'dart analyze finds no problem in $path.';
    // Errors first, then warnings, then the infos
    const order = [StatusTone.error, StatusTone.warning];
    int rank(DartDiagnostic diagnostic) {
      final index = order.indexOf(diagnostic.tone);
      return index < 0 ? order.length : index;
    }

    final sorted = [...found]..sort((a, b) => rank(a) - rank(b));
    return listed([
      for (final diagnostic in sorted)
        '${diagnostic.location.shownIn(projectPath)}: '
            '${_severityOf(diagnostic.tone)}: ${diagnostic.message} '
            '(${diagnostic.code})',
    ], AppMetric.aiDiagnosticsListed).join('\n');
  }

  /// What the file of [found] imports of the project, then the files
  /// depending on it and the tests reaching it, each list at most
  /// [AppMetric.aiReferencesListed] long, the others counted.
  static String fileDependencies(FileDependencies found) {
    String line(String heading, List<String> files) => AppStrings.countedTitle(
      '$heading (${files.length})',
      files.isEmpty
          ? AiStrings.noFile
          : listed(files, AppMetric.aiReferencesListed).join(', '),
    );
    return [
      found.path,
      line(AiStrings.filesItImports, found.imports),
      line(AiStrings.filesImportingIt, found.importers),
      line(AiStrings.filesReachingIt, found.indirect),
      line(AiStrings.testsReachingIt, found.tests),
    ].join('\n');
  }

  /// The problems of [kind] FIDE's analyses found, [issues]: each issue's
  /// label with the quick fix FIDE has for it, then what it found, a line
  /// each with its places, at most [AppMetric.aiFindingsListed] of them, or
  /// [AppMetric.aiFindingsSampled] of each issue when every kind is
  /// listed, the others counted; a line saying so when there is none.
  static String findings(FindingKind kind, List<QualityIssue> issues) {
    if (issues.isEmpty) return AiStrings.noFindings(kind.about);
    final limit = kind == FindingKind.all
        ? AppMetric.aiFindingsSampled
        : AppMetric.aiFindingsListed;
    return [
      AiStrings.findingsHeading,
      if (kind == FindingKind.spelling) AiStrings.spellingNote,
      for (final issue in issues) ...[
        '- ${issue.label}${_fixedBy(issue)}',
        for (final line in listed(_foundLines(issue), limit)) '  $line',
      ],
    ].join('\n').truncated(AppMetric.aiFindingsChars);
  }

  /// The FIDE quick fixes [issue] offers, as its line ends with them;
  /// empty when it offers none.
  static String _fixedBy(QualityIssue issue) => issue.quickFixes.isEmpty
      ? ''
      : AiStrings.fixedByQuickFix(
          issue.quickFixes.map((fix) => fix.label).join(', '),
        );

  /// What [issue] found, one `text: place, place` line per text, in the
  /// order found, its first [AppMetric.aiPackageUsagePlaces] places listed
  /// and the others counted: a word or a number is often in many.
  static Iterable<String> _foundLines(QualityIssue issue) {
    final byText = issue.findings.groupedBy((finding) => finding.text);
    return byText.entries.map(
      (entry) =>
          '${entry.key}: '
          '${listed(entry.value.map(issue.shownPlace), AppMetric.aiPackageUsagePlaces).join(', ')}',
    );
  }

  /// What [changes] git printed: the last commits, the files changed
  /// since, then their diff, cut to [AppMetric.aiGitChangesChars].
  static String gitChanges(GitChanges changes) {
    final GitChanges(:log, :status, :diff) = changes;
    return [
      if (log.isNotEmpty) 'Last commits:\n$log',
      status.isEmpty
          ? 'Nothing changed since the last commit.'
          : 'Changed since the last commit (git status):\n$status',
      if (diff.isNotEmpty) 'Diff against the last commit:\n$diff',
    ].join('\n\n').truncated(AppMetric.aiGitChangesChars);
  }

  /// How a test run went: the line it ends on when every test [passed],
  /// else the failures (each failed test's report and stack trace, as the
  /// console's Errors filter shows them), cut to
  /// [AppMetric.aiBuildErrorChars].
  static String testRun(TestRunOutcome outcome) {
    final log = outcome.log;
    if (outcome.passed) {
      final last = const LineSplitter()
          .convert(log.output)
          .lastWhere((line) => line.trim().isNotEmpty, orElse: () => '');
      return 'Tests passed. ${last.trim()}';
    }
    final failures = log.errorEntries.isEmpty ? log.text : log.errorEntries;
    return 'Tests failed:\n${failures.truncated(AppMetric.aiBuildErrorChars)}';
  }

  /// How `dart analyze` names a finding of [tone].
  static String _severityOf(StatusTone tone) => switch (tone) {
    StatusTone.error => DataKeys.error,
    StatusTone.warning => 'warning',
    _ => 'info',
  };
}
