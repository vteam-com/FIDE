import 'package:fide/models/coverage_area.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_state.dart';
import 'package:fide/models/file_coverage.dart';
import 'package:fide/models/grouping.dart';
import 'package:fide/models/project_paths.dart';
import 'package:path/path.dart' as p;

/// What is left to cover of a project, by area, the ones furthest behind
/// first: where a test pays most.
///
/// Made again from each report, it can keep the place of the user at work
/// in it: the order of the one before, and in it the files completed and
/// the gaps closed since, so covering a function moves nothing under the
/// eyes of who asked for it.
class CoverageOutline {
  const CoverageOutline._(this.rootPath, this.areas);

  /// The outline of [report]; in the order of [kept], an earlier outline
  /// of the same project, holding all it held, when given.
  factory CoverageOutline.of(CoverageReport report, {CoverageOutline? kept}) {
    final before = kept?.rootPath == report.rootPath
        ? kept?._byPath ?? const <String, CoverageOutlineFile>{}
        : const <String, CoverageOutlineFile>{};
    final paths = ProjectPaths(report.rootPath);
    final byFolder = report.files.groupedBy(
      (file) => p.posix.dirname(paths.relativeOf(file.path)),
    );
    final areas = [
      for (final MapEntry(key: folder, value: files) in byFolder.entries)
        CoverageArea(
          folder: folder,
          measured: [
            for (final file in files)
              if (file.state == CoverageState.measured) file,
          ],
          files: _inOrder(
            [
              for (final file in files)
                if (before.containsKey(file.path) ||
                    file.state == CoverageState.measured && !file.isComplete)
                  (file: file, closed: _closed(before[file.path], file)),
            ],
            before.keys.toList(),
            pathOf: (row) => row.file.path,
            leftOf: (row) => row.file.uncoveredLines.length,
          ),
        ),
    ].where((area) => area.files.isNotEmpty);
    return CoverageOutline._(
      report.rootPath,
      _inOrder(
        areas.toList(),
        [for (final area in kept?.areas ?? const <CoverageArea>[]) area.folder],
        pathOf: (area) => area.folder,
        leftOf: (area) => area.linesLeft,
      ),
    );
  }

  /// The areas with code left to cover, or completed since.
  final List<CoverageArea> areas;

  /// The project folder.
  final String rootPath;

  /// The files listed, by path, in order.
  Map<String, CoverageOutlineFile> get _byPath => {
    for (final area in areas)
      for (final row in area.files) row.file.path: row,
  };

  /// Whether the file at [path] is listed.
  bool holds(String path) => _byPath.containsKey(path);

  /// The gaps of [before] that [file] no longer has, with those closed
  /// before that: closed by the tests written since. None once the file
  /// changed, as nothing tells what runs in it now.
  static List<CoverageGap> _closed(
    CoverageOutlineFile? before,
    FileCoverage file,
  ) {
    if (before == null || file.state != CoverageState.measured) return const [];
    final left = {for (final gap in file.gaps) gap.name};
    return [
      for (final gap in [...before.closed, ...before.file.gaps])
        if (left.add(gap.name)) gap,
    ];
  }

  /// [items] as [order] lists their paths ([pathOf]), then those it
  /// doesn't hold, the most lines left ([leftOf]) first.
  static List<T> _inOrder<T>(
    List<T> items,
    List<String> order, {
    required String Function(T item) pathOf,
    required int Function(T item) leftOf,
  }) {
    final places = {for (final (index, path) in order.indexed) path: index};
    int placeOf(T item) => places[pathOf(item)] ?? order.length;
    return items..sort((a, b) {
      final byPlace = placeOf(a).compareTo(placeOf(b));
      if (byPlace != 0) return byPlace;
      final byLeft = leftOf(b).compareTo(leftOf(a));
      return byLeft != 0 ? byLeft : pathOf(a).compareTo(pathOf(b));
    });
  }
}
