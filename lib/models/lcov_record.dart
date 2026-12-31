import 'package:path/path.dart' as p;

/// One source file's record in an `lcov.info` report, as written by
/// `flutter test --coverage --branch-coverage`: how many times the tests
/// ran each instrumented line (`DA`) and entered each branch (`BRDA`).
class LcovRecord {
  /// Creates the record of the file at [path].
  const LcovRecord({
    required this.path,
    this.lineHits = const {},
    this.branchHits = const {},
  });

  /// lcov's marker of a branch whose condition never ran.
  static const String _notRun = '-';

  /// lcov record prefix of an instrumented line: `DA:<line>,<hits>`.
  static const String _linePrefix = 'DA:';

  /// lcov record prefix of a branch: `BRDA:<line>,<block>,<branch>,<taken>`.
  static const String _branchPrefix = 'BRDA:';

  /// lcov record prefix naming the source file.
  static const String _sourcePrefix = 'SF:';

  /// lcov's marker ending a source file's record.
  static const String _endOfRecord = 'end_of_record';

  /// Index of the times taken among a `BRDA` record's fields.
  static const int _takenField = 3;

  /// Fields of a `BRDA` record.
  static const int _branchFields = 4;

  /// For each 1-based line starting branches, how many times the tests
  /// entered each of them.
  final Map<int, List<int>> branchHits;

  /// How many times the tests ran each instrumented 1-based line.
  final Map<int, int> lineHits;

  /// The source file as the report names it: relative to the project or
  /// absolute.
  final String path;

  /// lcov record prefix of how many lines are instrumented: `LF:<count>`.
  static const String _linesFoundPrefix = 'LF:';

  /// lcov record prefix of how many lines ran: `LH:<count>`.
  static const String _linesHitPrefix = 'LH:';

  /// The file the record starting with [line], a line of a report, is of,
  /// as the report names it; null for any other line.
  static String? sourceIn(String line) => line.startsWith(_sourcePrefix)
      ? line.substring(_sourcePrefix.length).trim()
      : null;

  /// Whether [line], a line of a report, ends a file's record.
  static bool isEnd(String line) => line.trim() == _endOfRecord;

  /// Whether this is the record of [file], an absolute path, in the report
  /// of the project at [projectPath].
  bool isOf(String file, {required String projectPath}) =>
      p.equals(p.join(projectPath, path), file);

  /// Every record of the lcov report [content], in order; a record
  /// naming a file twice keeps the hits of both.
  static List<LcovRecord> parseAll(String content) {
    final records = <String, LcovRecord>{};
    String? path;
    var lines = <int, int>{};
    var branches = <int, List<int>>{};
    for (final raw in content.split('\n')) {
      final line = raw.trim();
      if (sourceIn(line) case final source?) {
        path = source;
        lines = {};
        branches = {};
      } else if (line.startsWith(_linePrefix)) {
        final fields = line.substring(_linePrefix.length).split(',');
        final at = int.tryParse(fields.first);
        if (at != null && fields.length > 1) {
          lines[at] = (lines[at] ?? 0) + _count(fields[1]);
        }
      } else if (line.startsWith(_branchPrefix)) {
        final fields = line.substring(_branchPrefix.length).split(',');
        final at = int.tryParse(fields.first);
        if (at != null && fields.length == _branchFields) {
          (branches[at] ??= []).add(_count(fields[_takenField]));
        }
      } else if (isEnd(line) && path != null) {
        final before = records[path];
        records[path] = before == null
            ? LcovRecord(path: path, lineHits: lines, branchHits: branches)
            : before._with(lines, branches);
        path = null;
      }
    }
    return records.values.toList();
  }

  /// This record with the hits of [other], another run's of the same code,
  /// added: the lines and branches are this record's, as the code is the
  /// same.
  LcovRecord plus(LcovRecord other) => LcovRecord(
    path: path,
    lineHits: {
      for (final MapEntry(key: line, value: hits) in lineHits.entries)
        line: hits + (other.lineHits[line] ?? 0),
    },
    branchHits: {
      for (final MapEntry(key: line, value: taken) in branchHits.entries)
        line: [
          for (final (index, count) in taken.indexed)
            count + (other.branchHits[line]?.elementAtOrNull(index) ?? 0),
        ],
    },
  );

  /// This record of code that moved: each line at the one [moved] gives
  /// for it, left out when it gives none.
  LcovRecord movedTo(Map<int, int> moved) => LcovRecord(
    path: path,
    lineHits: {
      for (final MapEntry(key: line, value: hits) in lineHits.entries)
        ?moved[line]: hits,
    },
    branchHits: {
      for (final MapEntry(key: line, value: taken) in branchHits.entries)
        ?moved[line]: taken,
    },
  );

  /// This record as `flutter test` writes it in an lcov report, its file
  /// named [source], ending with a line break.
  String toLcov(String source) => [
    '$_sourcePrefix$source',
    for (final MapEntry(key: line, value: hits) in lineHits.entries)
      '$_linePrefix$line,$hits',
    '$_linesFoundPrefix${lineHits.length}',
    '$_linesHitPrefix${lineHits.values.where((hits) => hits > 0).length}',
    for (final MapEntry(key: line, value: taken) in branchHits.entries)
      for (final (index, count) in taken.indexed)
        '$_branchPrefix$line,0,$index,$count',
    _endOfRecord,
    '',
  ].join('\n');

  /// [text] as a count of hits, lcov's [_notRun] or anything unreadable
  /// being none.
  static int _count(String text) =>
      text == _notRun ? 0 : int.tryParse(text) ?? 0;

  /// This record with the hits of [lines] and [branches] added.
  LcovRecord _with(Map<int, int> lines, Map<int, List<int>> branches) =>
      LcovRecord(
        path: path,
        lineHits: {
          ...lineHits,
          for (final MapEntry(:key, :value) in lines.entries)
            key: (lineHits[key] ?? 0) + value,
        },
        branchHits: {
          ...branchHits,
          for (final MapEntry(:key, :value) in branches.entries)
            key: [...?branchHits[key], ...value],
        },
      );
}
