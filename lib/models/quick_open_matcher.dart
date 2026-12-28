import 'package:path/path.dart' as p;

/// A path a [QuickOpenMatcher] ranks, read once: its [relative] path and
/// file [name], each also lowercased.
typedef _Candidate = ({
  String path,
  String relative,
  String lowerRelative,
  String name,
  String lowerName,
});

/// Ranks project files against a "Go to File" query the way VS Code's
/// Quick Open does: the query's letters must appear in order in the path,
/// and hits in the file name, next to each other or at word starts rank
/// higher.
///
/// A matcher reads its paths once ([QuickOpenMatcher.new]), so each
/// keystroke ([rankFor]) only scores them.
class QuickOpenMatcher {
  /// Creates the matcher of [paths], scored relative to [rootPath].
  QuickOpenMatcher(List<String> paths, {required String rootPath})
    : _candidates = [
        for (final path in paths)
          _candidateOf(path, p.relative(path, from: rootPath)),
      ];

  /// Score of each matched letter.
  static const int _letterScore = 1;

  /// Extra score of a letter matched right after the previous one.
  static const int _consecutiveBonus = 5;

  /// Extra score of a letter matched at the start of a word.
  static const int _wordStartBonus = 3;

  /// Extra score when the whole query appears as is.
  static const int _substringBonus = 10;

  /// Extra score when the letters all match in the file name.
  static const int _nameBonus = 20;

  /// Extra score when the file name starts with the query.
  static const int _namePrefixBonus = 40;

  /// Characters after which a new word starts.
  static const String _wordSeparators = r'/\_-. ';

  /// Whitespace, which the query ignores.
  static final RegExp _whitespace = RegExp(r'\s+');

  /// The paths ranked, in their order.
  final List<_Candidate> _candidates;

  /// Score of [relativePath] for [query], higher is better; null when the
  /// query's letters do not all appear in order in it.
  static int? score(String relativePath, String query) =>
      _scoreOf(_candidateOf(relativePath, relativePath), _needleOf(query));

  /// [paths] matching [query], best first then shortest, at most [limit];
  /// all of [paths], in their order, for an empty query. Paths are scored
  /// relative to [rootPath].
  static List<String> rank(
    List<String> paths,
    String query, {
    required String rootPath,
    required int limit,
  }) =>
      QuickOpenMatcher(paths, rootPath: rootPath).rankFor(query, limit: limit);

  /// Whether the name of the file at [path] starts with [query].
  static bool startsName(String path, String query) =>
      _candidateOf(path, path).lowerName.startsWith(_needleOf(query));

  /// The paths matching [query], best first then shortest, at most
  /// [limit]; all of them, in their order, for an empty query.
  List<String> rankFor(String query, {required int limit}) {
    final needle = _needleOf(query);
    if (needle.isEmpty) {
      return [for (final candidate in _candidates.take(limit)) candidate.path];
    }

    final scored = <(String, int)>[
      for (final candidate in _candidates)
        if (_scoreOf(candidate, needle) case final score?)
          (candidate.path, score),
    ];
    scored.sort((a, b) {
      final byScore = b.$2.compareTo(a.$2);
      if (byScore != 0) return byScore;
      final byLength = a.$1.length.compareTo(b.$1.length);
      return byLength != 0 ? byLength : a.$1.compareTo(b.$1);
    });
    return [for (final (path, _) in scored.take(limit)) path];
  }

  /// [path], read as [relative] for scoring.
  static _Candidate _candidateOf(String path, String relative) {
    final name = p.basename(relative);
    return (
      path: path,
      relative: relative,
      lowerRelative: relative.toLowerCase(),
      name: name,
      lowerName: name.toLowerCase(),
    );
  }

  /// [query] as it is matched: lowercase, without whitespace.
  static String _needleOf(String query) =>
      query.replaceAll(_whitespace, '').toLowerCase();

  /// Score of [candidate] for the lowercase [needle]; null when its
  /// letters do not all appear in order in it.
  static int? _scoreOf(_Candidate candidate, String needle) {
    if (needle.isEmpty) return 0;
    final nameScore = _subsequenceScore(
      candidate.name,
      candidate.lowerName,
      needle,
    );
    if (nameScore != null) {
      return nameScore +
          _nameBonus +
          (candidate.lowerName.startsWith(needle) ? _namePrefixBonus : 0);
    }
    return _subsequenceScore(
      candidate.relative,
      candidate.lowerRelative,
      needle,
    );
  }

  /// Score of the lowercase [needle]'s letters found in order in [text],
  /// [lower] lowercased, leftmost first; null when one is missing.
  static int? _subsequenceScore(String text, String lower, String needle) {
    var total = lower.contains(needle) ? _substringBonus : 0;
    var previous = -1;
    for (var at = 0; at < needle.length; at++) {
      final index = lower.indexOf(needle[at], previous + 1);
      if (index < 0) return null;
      total += _letterScore;
      if (index == previous + 1 && previous >= 0) total += _consecutiveBonus;
      if (_isWordStart(text, index)) total += _wordStartBonus;
      previous = index;
    }
    return total;
  }

  /// Whether [text] starts a word at [index]: its start, after a
  /// separator, or a capital after a lowercase letter.
  static bool _isWordStart(String text, int index) {
    if (index == 0) return true;
    final before = text[index - 1];
    if (_wordSeparators.contains(before)) return true;
    final current = text[index];
    return current != current.toLowerCase() && before == before.toLowerCase();
  }
}
