import 'package:fide/models/compile_error.dart';

/// What code fixed of a project's compile errors, and what it left.
class CompileFixResult {
  /// Creates the result of making the fixes [done] tells, in
  /// [changedFiles], [left] remaining.
  const CompileFixResult({
    required this.done,
    required this.changedFiles,
    required this.left,
  });

  /// What nothing was done of: the errors [left] are the project's.
  const CompileFixResult.none(this.left)
    : done = const [],
      changedFiles = const [];

  /// What was fixed, a line each: `lib/a.dart:12: Change 'a' to 'b'`.
  final List<String> done;

  /// The absolute paths of the files changed.
  final List<String> changedFiles;

  /// The errors no fix is sure for.
  final List<CompileError> left;

  /// Whether some error was fixed.
  bool get fixedSome => done.isNotEmpty;
}
