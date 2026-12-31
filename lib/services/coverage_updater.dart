import 'dart:convert';
import 'dart:io';

import 'package:fide/models/lcov_record.dart';
import 'package:fide/models/project_paths.dart';
import 'package:fide/services/coverage_times.dart';
import 'package:path/path.dart' as p;

/// Updates a project's coverage report with what a few tests ran, so new
/// tests and changed code show at once, without running every test again.
///
/// A few tests alone never make the report tell too little: tests just
/// written only add hits ([add]), and a file's record is replaced
/// ([replace]) only when every test reaching that file ran.
///
/// The report keeps the time of the full run that wrote it, as a file is
/// stale when it changed after it was measured ([CoverageTimes]).
///
/// It reads and writes files synchronously, so run it with `Isolate.run`.
abstract final class CoverageUpdater {
  /// Adds the hits of [records], what tests written since ran, to the
  /// report of the project at [projectPath]: for the files it holds that
  /// did not change since they were measured, as the lines of the others
  /// moved. Does nothing without a report.
  static void add(String projectPath, List<LcovRecord> records) {
    final times = CoverageTimes.readIn(projectPath);
    if (times == null) return;
    final measured = _recordsIn(projectPath);
    _write(projectPath, times, {
      for (final MapEntry(key: path, value: record) in _byPath(
        projectPath,
        records,
      ).entries)
        if (measured[path] case final before?
            when File(path).existsSync() && !times.isStale(projectPath, path))
          path: before.plus(record),
    });
  }

  /// Replaces the records of [files], absolute paths, in the report of the
  /// project at [projectPath] with those [records] hold, measured by a run
  /// started at [at] of every test reaching them; a file [records] leave
  /// out has nothing to cover. The other files get the hits added
  /// ([add]). Does nothing without a report.
  static void replace(
    String projectPath,
    List<LcovRecord> records, {
    required Set<String> files,
    required DateTime at,
  }) {
    final times = CoverageTimes.readIn(projectPath);
    if (times == null) return;
    final replaced = files.map(p.normalize).toSet();
    final ran = _byPath(projectPath, records);
    add(projectPath, [
      for (final MapEntry(key: path, value: record) in ran.entries)
        if (!replaced.contains(path)) record,
    ]);
    final updated = times.withAgain(projectPath, replaced, at);
    _write(projectPath, updated, {
      for (final path in replaced) path: ran[path],
    });
    updated.writeIn(projectPath);
  }

  /// The records of the report of the project at [projectPath], by
  /// absolute path.
  static Map<String, LcovRecord> _recordsIn(String projectPath) => _byPath(
    projectPath,
    LcovRecord.parseAll(
      File(ProjectPaths(projectPath).coverageLcov).readAsStringSync(),
    ),
  );

  /// [records] by the absolute path of their file.
  static Map<String, LcovRecord> _byPath(
    String projectPath,
    List<LcovRecord> records,
  ) => {
    for (final record in records) _pathOf(projectPath, record.path): record,
  };

  /// The absolute path of a file the report names [recorded].
  static String _pathOf(String projectPath, String recorded) =>
      p.normalize(p.join(projectPath, recorded));

  /// Writes [changed], records by absolute path, null to leave one out, in
  /// the report of the project at [projectPath], every other record kept
  /// as it is written, and the time of the full run of [times] kept.
  static void _write(
    String projectPath,
    CoverageTimes times,
    Map<String, LcovRecord?> changed,
  ) {
    if (changed.isEmpty) return;
    final paths = ProjectPaths(projectPath);
    final file = File(paths.coverageLcov);
    final written = StringBuffer();
    final left = {
      for (final MapEntry(key: path, value: record) in changed.entries)
        path: record?.toLcov(paths.relativeOf(path)) ?? '',
    };
    var section = StringBuffer();
    String? path;
    for (final line in const LineSplitter().convert(file.readAsStringSync())) {
      section.writeln(line);
      if (LcovRecord.sourceIn(line) case final source?) {
        path = _pathOf(projectPath, source);
      }
      if (!LcovRecord.isEnd(line)) continue;
      if (!changed.containsKey(path)) {
        written.write(section);
      } else {
        // Once, for a file the report names twice
        written.write(left.remove(path) ?? '');
      }
      section = StringBuffer();
      path = null;
    }
    left.values.forEach(written.write);
    file
      ..writeAsStringSync('$written')
      ..setLastModifiedSync(times.report);
  }
}
