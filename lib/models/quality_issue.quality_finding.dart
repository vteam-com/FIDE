import 'package:fide/models/source_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:flutter/foundation.dart';

/// One place in the project where a [QualityIssue] was found, such as a
/// hardcoded string on line 48 of a file.
///
/// Two findings at the same place saying the same, with the same [fix]
/// object, are equal: a fix has no value equality, as its edits' offsets
/// are only right for the analysis that made it.
@immutable
class QualityFinding {
  /// Creates the finding at [location], its file's path absolute, fixed
  /// alone by [fix] when code can.
  const QualityFinding({required this.location, required this.text, this.fix});

  /// The fix of this finding alone, made by code, its edits' paths
  /// project-relative; null when only the issue's own fixes, if any,
  /// apply.
  final SourceFix? fix;

  /// Where it was found: the file's absolute path and 1-based line.
  final SourceLocation location;

  /// What was found there, such as the string or symbol.
  final String text;

  @override
  int get hashCode => Object.hash(location, text, fix);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QualityFinding &&
          other.location == location &&
          other.text == text &&
          other.fix == fix;
}
