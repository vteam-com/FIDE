import 'package:fide/models/source_location.dart';

/// A word of the project's text that no known word matches, and where it
/// is.
class SpellingFinding {
  /// Creates the finding of [word] at [location], its file's path absolute.
  const SpellingFinding({required this.location, required this.word});

  /// Where the word is: the file's absolute path and 1-based line.
  final SourceLocation location;

  /// The unknown word, lowercase.
  final String word;
}
