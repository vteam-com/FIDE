import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';

/// One problem `dart analyze` reports, such as an unused import on line 3
/// of a file.
class DartDiagnostic {
  /// Creates the diagnostic at 1-based [line] of the file at absolute
  /// [path].
  DartDiagnostic({
    required String path,
    required int line,
    required this.tone,
    required this.code,
    required this.message,
  }) : location = SourceLocation(path, line);

  /// The diagnostic's name, such as `unused_import`.
  final String code;

  /// 1-based line in the file.
  int get line => location.line;

  /// Where the problem is: the file, by absolute path, and the line.
  final SourceLocation location;

  /// What is wrong, as the analyzer words it.
  final String message;

  /// Absolute path of the file.
  String get path => location.path;

  /// How serious it is: an error, a warning or an info.
  final StatusTone tone;
}
