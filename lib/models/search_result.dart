import 'package:fide/models/source_location.dart';

/// One match of a project search.
class SearchResult {
  /// Where the match is: its file and 1-based line.
  final SourceLocation location;

  /// The whole matching line.
  final String lineContent;

  /// Offset in [lineContent] where the match starts.
  final int matchStart;

  /// Offset in [lineContent] just past the match.
  final int matchEnd;

  /// Creates a match.
  const SearchResult({
    required this.location,
    required this.lineContent,
    required this.matchStart,
    required this.matchEnd,
  });
}
