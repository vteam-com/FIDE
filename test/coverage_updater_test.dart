import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/lcov_record.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/coverage_analyzer.dart';
import 'package:fide/services/coverage_updater.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'test_files.dart';

void main() {
  final project = useTempDir('fide_updater_');

  /// When the files were last changed before the full run.
  final written = DateTime(2026);

  /// When the full run measured them.
  final measured = DateTime(2026, 2);

  /// When a file changed after it.
  final changed = DateTime(2026, 3);

  /// When a run measured it again.
  final again = DateTime(2026, 4);

  const cart = 'lib/cart.dart';
  const user = 'lib/user.dart';

  /// The absolute path of [path], relative to the project.
  String pathOf(String path) => p.join(project().path, path);

  /// The report as FIDE reads it.
  CoverageReport read() => const CoverageAnalyzer().analyze(project().path);

  setUp(() {
    for (final path in [cart, user]) {
      writeFile(
        pathOf(path),
        'int a() => 1;\nint b() => 2;\n',
      ).setLastModifiedSync(written);
    }
    writeFile(ProjectPaths(project().path).coverageLcov, '''
TN:kept as another tool wrote it
SF:lib/cart.dart
DA:1,1
DA:2,0
end_of_record
SF:lib/user.dart
DA:1,0
DA:2,0
end_of_record
''').setLastModifiedSync(measured);
  });

  test('adds what new tests ran, the time of the full run kept', () {
    CoverageUpdater.add(project().path, const [
      LcovRecord(path: user, lineHits: {1: 1, 2: 0}),
    ]);

    final report = read();
    expect(report.measuredAt, measured);
    expect(report.fileAt(pathOf(user))!.lineHits, {1: 1, 2: 0});
    expect(report.fileAt(pathOf(cart))!.lineHits, {1: 1, 2: 0});
    expect(
      File(ProjectPaths(project().path).coverageLcov).readAsStringSync(),
      startsWith('TN:kept as another tool wrote it\n'),
    );
  });

  test('adds nothing to a file changed since, nor to one not measured', () {
    File(pathOf(user)).setLastModifiedSync(changed);
    writeFile(pathOf('lib/new.dart'), 'int c() => 1;\n');

    CoverageUpdater.add(project().path, const [
      LcovRecord(path: user, lineHits: {1: 1, 2: 1}),
      LcovRecord(path: 'lib/new.dart', lineHits: {1: 1}),
    ]);

    final report = read();
    expect(report.fileAt(pathOf(user))!.state, CoverageState.stale);
    expect(report.fileAt(pathOf(user))!.linesHit, 0);
    expect(
      report.fileAt(pathOf('lib/new.dart'))!.state,
      CoverageState.notMeasured,
    );
  });

  test('a file every test reaching it ran is measured again, whatever it '
      'held', () {
    writeFile(pathOf(cart), 'int a() => 1;\n').setLastModifiedSync(changed);
    expect(CoverageAnalyzer.staleIn(project().path), [pathOf(cart)]);

    CoverageUpdater.replace(
      project().path,
      const [
        LcovRecord(path: cart, lineHits: {1: 0}),
        LcovRecord(path: user, lineHits: {1: 1, 2: 0}),
      ],
      files: {pathOf(cart)},
      at: again,
    );

    final report = read();
    final file = report.fileAt(pathOf(cart))!;
    expect(file.state, CoverageState.measured);
    expect(file.lineHits, {1: 0}, reason: 'the old hits are the old code\'s');
    expect(report.fileAt(pathOf(user))!.lineHits, {1: 1, 2: 0});
    expect(report.measuredAgain, 1);
    expect(CoverageAnalyzer.staleIn(project().path), isEmpty);
  });

  test('a file with nothing to cover, measured again, is complete', () {
    writeFile(
      pathOf(cart),
      'abstract class A {}\n',
    ).setLastModifiedSync(changed);

    CoverageUpdater.replace(
      project().path,
      const [],
      files: {pathOf(cart)},
      at: again,
    );

    final file = read().fileAt(pathOf(cart))!;
    expect(file.state, CoverageState.measured);
    expect(file.percent, AppMetric.percent);
  });

  test('a file changed after it was measured again is stale again, and a new '
      'full run measures everything', () {
    CoverageUpdater.replace(
      project().path,
      const [
        LcovRecord(path: cart, lineHits: {1: 1}),
      ],
      files: {pathOf(cart)},
      at: again,
    );
    final later = again.add(const Duration(days: 1));
    File(pathOf(cart)).setLastModifiedSync(later);
    expect(read().fileAt(pathOf(cart))!.state, CoverageState.stale);

    File(ProjectPaths(project().path).coverageLcov)
        .setLastModifiedSync(later.add(const Duration(days: 1)));
    expect(read().stale, isEmpty);
    expect(read().measuredAgain, 0);
  });

  test('without a report there is nothing to update', () {
    File(ProjectPaths(project().path).coverageLcov).deleteSync();

    CoverageUpdater.add(project().path, const [LcovRecord(path: cart)]);

    expect(
      File(ProjectPaths(project().path).coverageLcov).existsSync(),
      isFalse,
    );
  });
}
