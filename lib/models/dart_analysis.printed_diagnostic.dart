import 'package:fide/models/dart_analysis.printed_context.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';

/// One diagnostic as `dart analyze` prints it, with its column, which
/// orders it among those of its file, and the places it points at: what
/// `DartAnalysis.printed` writes out as `dart analyze` would, from
/// diagnostics another analysis of the same code reported, such as the
/// Dart language server's.
class PrintedDiagnostic {
  /// Creates the diagnostic at [location].
  const PrintedDiagnostic({
    required this.tone,
    required this.location,
    required this.message,
    required this.code,
    this.contexts = const [],
  });

  /// The diagnostic's name, such as `unused_import`.
  final String code;

  /// The places it points at, printed under it.
  final List<PrintedContext> contexts;

  /// Where it is: the file, by absolute path, the line and the column, in
  /// UTF-16 code units, as the analyzer counts it.
  final SourceLocation location;

  /// What is wrong, then how to fix it when the analyzer tells, on one
  /// line: `Unused import: 'dart:io'. Try removing the import directive.`
  final String message;

  /// How serious it is: an error, a warning or an info.
  final StatusTone tone;
}
