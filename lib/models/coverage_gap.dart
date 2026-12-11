import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/source_location.dart';
import 'package:path/path.dart' as p;

/// A declaration of a file whose lines the tests never ran, or whose
/// branches they never entered: what to test, remove or leave out.
class CoverageGap {
  /// Creates the gap of the declaration [name] at [location], its file's
  /// path absolute.
  const CoverageGap({
    required this.location,
    required this.name,
    required this.lines,
    required this.kind,
  });

  /// What closes the gap.
  final CoverageGapKind kind;

  /// The file's absolute path and the 1-based line the declaration starts
  /// on, after its doc comment.
  final SourceLocation location;

  /// The 1-based lines of the declaration never run or starting a branch
  /// never entered, in order.
  final List<int> lines;

  /// The declaration, such as `Cart.total`, a member named after its
  /// class, a `State`'s after its widget; the file's name when no
  /// declaration holds the lines.
  final String name;

  /// The request asking the AI to write the tests running the gap's
  /// lines in [testPath], the paths shown relative to [rootPath]: the
  /// tests' checks are what code can't decide.
  String testRequest({required String testPath, required String rootPath}) =>
      'Write tests running lines $ranges of `$name` in '
      '${p.relative(location.path, from: rootPath)}, which no test runs yet: add '
      'them to ${p.relative(testPath, from: rootPath)}, creating it if '
      'needed, each checking what the code does there, its outcome or its '
      'effect. Change no file under lib.';

  /// [lines] as ranges, such as `12-15, 20`.
  String get ranges {
    final parts = <String>[];
    var start = lines.first;
    var end = start;
    for (final line in lines.skip(1)) {
      if (line == end + 1) {
        end = line;
        continue;
      }
      parts.add(start == end ? '$start' : '$start-$end');
      start = end = line;
    }
    parts.add(start == end ? '$start' : '$start-$end');
    return parts.join(', ');
  }
}
