import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/services/coverage_analyzer.dart';
import 'package:fide/services/coverage_harness.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'test_files.dart';

void main() {
  final project = useTempDir('fide_coverage_');

  /// Writes [content] at the project-relative [path], modified at [at]
  /// when given.
  void write(String path, String content, {DateTime? at}) {
    final file = writeFile(p.join(project().path, path), content);
    if (at != null) file.setLastModifiedSync(at);
  }

  /// The absolute path of the project-relative [path].
  String pathOf(String path) => p.normalize(p.join(project().path, path));

  final before = DateTime(2026);
  final after = DateTime(2026, 2);

  test('without a report every file is not measured', () {
    write('lib/a.dart', 'int a() => 1;\n');

    final report = const CoverageAnalyzer().analyze(project().path);

    expect(report.hasReport, isFalse);
    expect(report.notMeasured.map((file) => file.path), [pathOf('lib/a.dart')]);
    expect(report.isComplete, isFalse);
  });

  test('joins the report with the files of lib, telling stale and '
      'unloaded files, leaving out generated code and deleted files', () {
    write('lib/a.dart', 'int a() => 1;\n', at: before);
    write('lib/b.dart', 'int b() => 1;\n', at: after);
    write('lib/c.dart', 'int c() => 1;\n', at: before);
    write('lib/d.g.dart', 'int d() => 1;\n', at: before);
    write('coverage/lcov.info', '''
SF:lib/a.dart
DA:1,1
DA:2,0
BRDA:2,0,0,0
end_of_record
SF:lib/b.dart
DA:1,1
end_of_record
SF:lib/d.g.dart
DA:1,0
end_of_record
SF:lib/gone.dart
DA:1,0
end_of_record
''', at: DateTime(2026, 1, 2));

    final report = const CoverageAnalyzer().analyze(project().path);

    expect(report.files.map((file) => (p.basename(file.path), file.state)), [
      ('a.dart', CoverageState.measured),
      ('b.dart', CoverageState.stale),
      ('c.dart', CoverageState.notMeasured),
    ]);
    final a = report.fileAt(pathOf('lib/a.dart'))!;
    expect(a.uncoveredLines, [2]);
    expect(a.percent, AppMetric.percent ~/ 2);
    expect(report.linesFound, 3);
    expect(report.linesHit, 2);
    expect(report.branchesFound, 1);
    expect(report.branchPercent, 0);
  });

  test('counts no widget preview, but an annotated constructor the app '
      'calls', () {
    write('lib/a.dart', '''
@Preview(name: 'A')
Widget aPreview() => const A();
class A {
  @Preview()
  A.small();
  @Preview()
  static Widget preview() => A.small();
}
''', at: before);
    write('coverage/lcov.info', '''
SF:lib/a.dart
DA:1,0
DA:2,0
DA:5,0
DA:6,1
DA:7,0
BRDA:2,0,0,0
end_of_record
''', at: DateTime(2026, 1, 2));

    final file = const CoverageAnalyzer().analyze(project().path).files.single;

    expect(file.lineHits, {5: 0});
    expect(file.branchHits, isEmpty);
  });

  test('puts a line missed at an annotation in the declaration under '
      'it', () {
    write('lib/a.dart', '''
class A {
  @override
  String toString() {
    return 'A';
  }
}
''', at: before);
    write('coverage/lcov.info', '''
SF:lib/a.dart
DA:2,0
DA:4,0
end_of_record
''', at: DateTime(2026, 1, 2));

    final file = const CoverageAnalyzer().analyze(project().path).files.single;

    expect(file.gaps.single.name, 'A.toString');
    expect(file.gaps.single.lines, [2, 4]);
    expect(file.gaps.single.location.line, 3);
  });

  test('counts the coverage:ignore comments, leaving out ignored files', () {
    write('lib/a.dart', '''
// coverage:ignore-file
int a() => 1;
''');
    write('lib/b.dart', '''
int b() => 1; // coverage:ignore-line
// coverage:ignore-start
int c() => 1;
// coverage:ignore-end
''');
    write('coverage/lcov.info', 'SF:lib/b.dart\nDA:1,1\nend_of_record\n');

    final report = const CoverageAnalyzer().analyze(project().path);

    expect(report.ignoredPlaces, 3);
    expect(report.files.map((file) => p.basename(file.path)), ['b.dart']);
    expect(report.isComplete, isTrue);
    expect(report.percent, AppMetric.percent);
  });

  test('lists the gaps of the files measured and the steps closing them, '
      'the cheapest first, with the coverage each leads to', () {
    write('lib/a.dart', '''
void main() {
  run();
}

int used() {
  return 1;
}
''', at: before);
    write('coverage/lcov.info', '''
SF:lib/a.dart
DA:1,0
DA:2,0
DA:6,1
DA:7,0
end_of_record
''', at: after);

    final report = const CoverageAnalyzer().analyze(project().path);

    expect(report.gaps.map((gap) => gap.name), ['main', 'used']);
    expect(
      report.steps.map((step) => (step.kind, step.lines, step.percentAfter)),
      [
        (CoverageGapKind.entryPoint, 2, AppMetric.percent ~/ 2),
        (CoverageGapKind.untested, 1, AppMetric.percent),
      ],
    );
    expect(report.steps.first.files, {pathOf('lib/a.dart')});
  });

  test('after a run with the harness, a library it loaded and the report '
      'leaves out, and its parts, have nothing to cover', () {
    write('pubspec.yaml', 'name: app\n');
    write('lib/a.dart', "part 'a_part.dart';\n", at: before);
    write('lib/a_part.dart', "part of 'a.dart';\n", at: before);
    write('lib/web.dart', "import 'dart:html';\n", at: before);
    expect(const CoverageHarness().write(project().path), isNotNull);
    write('coverage/lcov.info', '', at: after);

    final report = const CoverageAnalyzer().analyze(project().path);

    expect(report.files.map((file) => (p.basename(file.path), file.state)), [
      ('a.dart', CoverageState.measured),
      ('a_part.dart', CoverageState.measured),
      ('web.dart', CoverageState.notMeasured),
    ]);
    expect(report.fileAt(pathOf('lib/a.dart'))!.isComplete, isTrue);
  });
}
