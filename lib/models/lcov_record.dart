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
      if (line.startsWith(_sourcePrefix)) {
        path = line.substring(_sourcePrefix.length);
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
      } else if (line == _endOfRecord && path != null) {
        final before = records[path];
        records[path] = before == null
            ? LcovRecord(path: path, lineHits: lines, branchHits: branches)
            : before._with(lines, branches);
        path = null;
      }
    }
    return records.values.toList();
  }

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
