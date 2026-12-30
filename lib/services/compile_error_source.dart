import 'package:fide/models/compile_error.dart';
import 'package:fide/models/offered_fix.dart';

/// An analysis of a project kept running while its compile errors are
/// fixed, such as a Dart language server's of its own.
abstract interface class CompileErrorSource {
  /// The project's compile errors as its files are on disk; null when the
  /// analysis can't tell, or [stop] completes first.
  Future<List<CompileError>?> errors({Future<void>? stop});

  /// The fixes offered for [error], one [errors] last told, no file
  /// written since, as the analysis ranks them.
  Future<List<OfferedFix>> fixesOf(CompileError error);

  /// Notes that the files at the absolute [paths] were written, so
  /// [errors] reads them again.
  void didWrite(Iterable<String> paths);

  /// Ends the analysis.
  void dispose();
}
