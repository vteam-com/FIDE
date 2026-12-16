import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quality_issue_index.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
import 'package:flutter_test/flutter_test.dart';

/// The file most findings are in.
const String _concert = '/project/lib/models/concert.dart';

/// A finding at [line] of the file at [path] saying [text].
QualityFinding _at(String path, int line, String text) =>
    QualityFinding(location: SourceLocation(path, line), text: text);

void main() {
  final strings = QualityIssue(
    label: 'Hardcoded strings',
    findings: [
      _at(_concert, 48, '"Unknown Performer"'),
      _at('/project/lib/home.dart', 3, '"Welcome"'),
      _at(_concert, 50, '"Encore"'),
      _at(_concert, 48, '"Tickets"'),
    ],
  );
  final numbers = QualityIssue(
    label: 'Magic numbers',
    tone: StatusTone.error,
    findings: [_at('/project/lib/models/../models/concert.dart', 48, '42')],
  );
  final index = QualityIssueIndex([strings, numbers]);

  test("lists a file's issues in their order, each with its findings "
      'there alone, whatever way its path is written', () {
    final inFile = index.issuesIn(_concert);

    expect(inFile.map((issue) => issue.label), [strings.label, numbers.label]);
    expect(inFile.first.findings.map((finding) => finding.text), [
      '"Unknown Performer"',
      '"Encore"',
      '"Tickets"',
    ]);
    expect(inFile.last.tone, StatusTone.error);
  });

  test("lists a line's issues, the same list each time", () {
    final onLine = index.issuesAt(_concert, 48);

    expect(onLine.map((issue) => issue.findings.length), [2, 1]);
    expect(index.issuesAt(_concert, 48), same(onLine));
    expect(
      index.issuesAt(_concert, 50).single.findings.single.text,
      '"Encore"',
    );
  });

  test('a line or a file without findings has the same empty list', () {
    expect(index.issuesAt(_concert, 49), isEmpty);
    expect(index.issuesAt(_concert, 49), same(index.issuesAt(_concert, 1)));
    expect(index.issuesIn('/project/lib/a.dart'), isEmpty);
    expect(QualityIssueIndex.empty.issuesAt(_concert, 48), isEmpty);
  });

  test('issues saying the same are equal, whatever object holds them', () {
    QualityIssue copy() =>
        QualityIssue(label: strings.label, findings: [...strings.findings]);

    expect(copy(), strings);
    expect(copy().hashCode, strings.hashCode);
    expect(copy().withFindings(const []), isNot(strings));
  });
}
