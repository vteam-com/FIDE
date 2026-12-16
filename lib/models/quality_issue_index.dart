import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:path/path.dart' as p;

/// The issues of the project's quality by file and by line, each holding
/// only its findings there, worked out once per quality: the editor's
/// marks, its light bulb and the Info tab's On This Line find a file's or
/// a line's issues in a lookup, never going through every finding of the
/// project again as the caret moves.
class QualityIssueIndex {
  /// Indexes the findings of [issues], keeping their order and each
  /// issue's order of findings.
  factory QualityIssueIndex(Iterable<QualityIssue> issues) {
    final byFile = <String, List<QualityIssue>>{};
    final byLine = <String, Map<int, List<QualityIssue>>>{};
    for (final issue in issues) {
      final inFiles = <String, List<QualityFinding>>{};
      for (final finding in issue.findings) {
        (inFiles[p.normalize(finding.location.path)] ??= []).add(finding);
      }
      for (final MapEntry(key: path, value: found) in inFiles.entries) {
        (byFile[path] ??= []).add(issue.withFindings(found));
        final onLines = <int, List<QualityFinding>>{};
        for (final finding in found) {
          (onLines[finding.location.line] ??= []).add(finding);
        }
        final lines = byLine[path] ??= {};
        for (final MapEntry(key: line, value: onLine) in onLines.entries) {
          (lines[line] ??= []).add(issue.withFindings(onLine));
        }
      }
    }
    return QualityIssueIndex._(byFile, byLine);
  }

  const QualityIssueIndex._(this._byFile, this._byLine);

  /// No issue found anywhere, as before the project is analyzed.
  static const QualityIssueIndex empty = QualityIssueIndex._({}, {});

  /// The issues found in each file, by normalized absolute path.
  final Map<String, List<QualityIssue>> _byFile;

  /// The issues found on each 1-based line of each file, by normalized
  /// absolute path.
  final Map<String, Map<int, List<QualityIssue>>> _byLine;

  /// The issues found on 1-based [line] of the file at [path], absolute,
  /// each holding only its findings there, in their order; the same list
  /// each time it is asked, empty and constant when there is none.
  List<QualityIssue> issuesAt(String path, int line) =>
      _byLine[p.normalize(path)]?[line] ?? const [];

  /// The issues found in the file at [path], absolute, each holding only
  /// its findings there, in their order; empty when there is none.
  List<QualityIssue> issuesIn(String path) =>
      _byFile[p.normalize(path)] ?? const [];
}
