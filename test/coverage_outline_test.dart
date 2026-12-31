import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_outline.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/source_location.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const root = '/project';
  const half = 50;

  /// The coverage of the file at [path], a gap on each line of [never],
  /// named after it, one other line run.
  FileCoverage file(
    String path,
    List<int> never, {
    CoverageState state = CoverageState.measured,
  }) => FileCoverage(
    path: '$root/$path',
    state: state,
    lineHits: {1: 1, for (final line in never) line: 0},
    gaps: [
      for (final line in never)
        CoverageGap(
          location: SourceLocation('$root/$path', line),
          name: 'line$line',
          lines: [line],
          kind: CoverageGapKind.untested,
        ),
    ],
  );

  /// The report of [files].
  CoverageReport report(List<FileCoverage> files) =>
      CoverageReport(rootPath: root, measuredAt: DateTime(2026), files: files);

  /// The areas of [outline], each with its files' paths.
  List<List<String>> listed(CoverageOutline outline) => [
    for (final area in outline.areas)
      [
        area.folder,
        for (final row in area.files) row.file.path.split('/').last,
      ],
  ];

  final first = report([
    file('lib/audio/a.dart', [2]),
    file('lib/audio/b.dart', [2, 3]),
    file('lib/audio/whole.dart', []),
    file('lib/data/c.dart', [2, 3, 4, 5]),
    file('lib/whole/d.dart', []),
  ]);

  test('lists the folders left to cover, then their files, the most lines '
      'left first', () {
    final outline = CoverageOutline.of(first);

    expect(listed(outline), [
      ['lib/data', 'c.dart'],
      ['lib/audio', 'b.dart', 'a.dart'],
    ]);
    final audio = outline.areas.last;
    expect(audio.linesLeft, 3);
    expect(audio.percent, half, reason: 'its complete files count too');
  });

  test('keeps the place of who works in it: nothing moves, what is closed '
      'stays, told so', () {
    final covered = report([
      file('lib/audio/a.dart', [2]),
      file('lib/audio/b.dart', [3]),
      file('lib/data/c.dart', []),
      file('lib/data/new.dart', [2]),
    ]);

    final kept = CoverageOutline.of(covered, kept: CoverageOutline.of(first));

    expect(listed(kept), [
      ['lib/data', 'c.dart', 'new.dart'],
      ['lib/audio', 'b.dart', 'a.dart'],
    ]);
    final b = kept.areas.last.files.first;
    expect(b.closed.map((gap) => gap.name), ['line2']);
    expect(b.file.gaps.map((gap) => gap.name), ['line3']);
    expect(kept.areas.first.files.first.closed, hasLength(4));

    final again = CoverageOutline.of(covered, kept: kept);
    expect(again.areas.last.files.first.closed, hasLength(1));
    expect(listed(CoverageOutline.of(covered)), [
      ['lib/audio', 'a.dart', 'b.dart'],
      ['lib/data', 'new.dart'],
    ]);
  });

  test('a file changed since keeps its place, telling nothing closed', () {
    final outline = CoverageOutline.of(
      report([file('lib/data/c.dart', [], state: CoverageState.stale)]),
      kept: CoverageOutline.of(first),
    );

    expect(outline.holds('$root/lib/data/c.dart'), isTrue);
    expect(outline.areas.single.files.single.closed, isEmpty);
  });

  test('another project\'s outline is not kept', () {
    final outline = CoverageOutline.of(
      CoverageReport(
        rootPath: '/other',
        measuredAt: DateTime(2026),
        files: const [],
      ),
      kept: CoverageOutline.of(first),
    );

    expect(outline.areas, isEmpty);
  });
}
