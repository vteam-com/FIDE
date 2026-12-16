import 'package:fide/models/dart_analysis.printed_diagnostic.dart';

/// An analysis of a project kept running, such as the Dart language
/// server's, whose diagnostics can stand in for a `dart analyze` run: the
/// same analyzer, options and files.
abstract interface class ProjectDiagnosticsSource {
  /// Whether it ended its first analysis of the project, so its
  /// diagnostics cover every file.
  bool get hasAnalyzed;

  /// The files it analyzes as an editor shows them rather than as saved,
  /// by absolute path.
  Set<String> get shownFiles;

  /// How many files were written that it can't be made to read again at
  /// once, so its diagnostics may lag behind them: a file other than Dart
  /// source (pubspec.yaml, analysis_options.yaml), one outside the
  /// project or one gone.
  int get lateWrites;

  /// Every diagnostic of the project once it has read again the Dart files
  /// written since it was last asked, then analyzed what changed, as
  /// `dart analyze` would print them; null when they can't stand in for
  /// it: it has stopped, a diagnostic is one `dart analyze` doesn't print,
  /// or [stop] completes first.
  Future<List<PrintedDiagnostic>?> settledDiagnostics({Future<void>? stop});
}
