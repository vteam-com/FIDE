import 'package:fide/models/source_location.dart';

/// A word of the project's text that no known word matches, where it is,
/// and the closest known word, if one is near.
class SpellingFinding {
  /// Creates the finding of [word] at [location], its file's path absolute.
  const SpellingFinding({
    required this.location,
    required this.word,
    this.suggestion,
  });

  /// Where the word is: the file's absolute path and 1-based line.
  final SourceLocation location;

  /// The unknown word, lowercase.
  final String word;

  /// The closest known word, lowercase; null when none is near.
  final String? suggestion;
}
