import 'package:fide/models/source_location.dart';

/// One place in the project where a [QualityIssue] was found, such as a
/// hardcoded string on line 48 of a file.
class QualityFinding {
  /// Creates the finding at [location], its file's path absolute.
  const QualityFinding({required this.location, required this.text});

  /// Where it was found: the file's absolute path and 1-based line.
  final SourceLocation location;

  /// What was found there, such as the string or symbol.
  final String text;
}
