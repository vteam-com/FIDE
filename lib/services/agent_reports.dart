import 'dart:convert';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/dart_analysis.dart_diagnostic.dart';
import 'package:fide/models/git_changes.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/models/test_run_outcome.dart';
import 'package:fide/models/text_truncation.dart';
import 'package:path/path.dart' as p;

/// The text the AI agent's tools answer with for what FIDE's services
/// find, bounded, so the services return their findings as data and
/// tell the model nothing themselves.
abstract final class AgentReports {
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
    final listed = sorted.take(AppMetric.aiDiagnosticsListed);
    return [
      for (final diagnostic in listed)
        '${p.relative(diagnostic.path, from: projectPath)}:${diagnostic.line}: '
            '${_severityOf(diagnostic.tone)}: ${diagnostic.message} '
            '(${diagnostic.code})',
      if (sorted.length > listed.length)
        '… and ${sorted.length - listed.length} more.',
    ].join('\n');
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
