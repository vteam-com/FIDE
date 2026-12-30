import 'package:fide/models/compile_error.dart';
import 'package:fide/models/error_fix.dart';
import 'package:fide/services/chat_model.dart';

/// Finds the compile errors of a project that have a single right fix, one
/// kind of mistake each: a new kind is a finder of its own, given to the
/// `CompileErrorFixer`. What has two plausible fixes is left out, for the
/// AI or the user to judge.
abstract interface class ErrorFixFinder {
  /// The fixes it is sure of among those of [errors], the project's as its
  /// files are now, at most one per error. One looking long stops once
  /// [cancel] is cancelled, throwing an [AiCancelledException].
  Future<List<ErrorFix>> fixesOf(
    List<CompileError> errors, {
    AiCancelToken? cancel,
  });
}
