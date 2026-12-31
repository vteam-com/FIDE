import 'dart:convert';
import 'dart:io';

import 'package:fide/models/json_map.dart';
import 'package:fide/models/project_paths.dart';
import 'package:path/path.dart' as p;

/// When a project's coverage report measured each of its files: when the
/// last full test run wrote the report, but for the files a run of the
/// tests reaching them measured again since ([measuredAgain]).
///
/// Those are kept beside the coverage harness, in the project's
/// `.dart_tool` folder, with the time of the report they complete: a new
/// full run measures every file, so it makes them void.
class CoverageTimes {
  /// Creates the times of a report written at [report], the files of
  /// [_again], by path relative to the project, measured since.
  const CoverageTimes(this.report, [this._again = const {}]);

  /// The key of the time of the report the others complete.
  static const String _reportKey = 'report';

  /// The key of the files measured again, each with its time.
  static const String _filesKey = 'files';

  final Map<String, DateTime> _again;

  /// When the last full test run wrote the report.
  final DateTime report;

  /// How many files were measured again since the full run.
  int get againCount => _again.length;

  /// The times of the report of the project at [projectPath]; null when it
  /// has none.
  static CoverageTimes? readIn(String projectPath) {
    final lcov = File(ProjectPaths(projectPath).coverageLcov);
    if (!lcov.existsSync()) return null;
    final report = lcov.lastModifiedSync();
    final file = _fileIn(projectPath);
    final kept = file.existsSync() ? jsonMapOf(file.readAsStringSync()) : null;
    final files = kept?[_filesKey];
    if (kept?[_reportKey] != report.microsecondsSinceEpoch ||
        files is! Map<String, dynamic>) {
      return CoverageTimes(report);
    }
    return CoverageTimes(report, {
      for (final MapEntry(key: path, value: time) in files.entries)
        if (time is int) path: DateTime.fromMicrosecondsSinceEpoch(time),
    });
  }

  /// Whether the file at [path], absolute, in the project at
  /// [projectPath], was measured again since the full run.
  bool measuredAgain(String projectPath, String path) =>
      _again.containsKey(ProjectPaths(projectPath).relativeOf(path));

  /// Whether the file at [path], absolute, in the project at
  /// [projectPath], changed after it was measured.
  bool isStale(String projectPath, String path) => File(path)
      .lastModifiedSync()
      .isAfter(_again[ProjectPaths(projectPath).relativeOf(path)] ?? report);

  /// These times with [files], absolute paths in the project at
  /// [projectPath], measured again at [at].
  CoverageTimes withAgain(
    String projectPath,
    Iterable<String> files,
    DateTime at,
  ) => CoverageTimes(report, {
    ..._again,
    for (final file in files) ProjectPaths(projectPath).relativeOf(file): at,
  });

  /// Keeps these times for the project at [projectPath], creating the
  /// folder holding them.
  void writeIn(String projectPath) => _fileIn(projectPath)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync(
      jsonEncode({
        _reportKey: report.microsecondsSinceEpoch,
        _filesKey: {
          for (final MapEntry(key: path, value: time) in _again.entries)
            path: time.microsecondsSinceEpoch,
        },
      }),
    );

  /// The file keeping the times of the project at [projectPath].
  static File _fileIn(String projectPath) =>
      File(p.join(ProjectPaths(projectPath).fideDir, 'coverage_times.json'));
}
