import 'package:fide/models/source_location.dart';

/// What makes two compile errors the same one, wherever other edits moved
/// it in its file.
typedef CompileErrorIdentity = ({String path, String code, String message});

/// An error keeping the project from compiling.
class CompileError {
  /// Creates the error [code] at [location], on [subject] at [offset] of
  /// its file.
  const CompileError({
    required this.location,
    required this.offset,
    required this.subject,
    required this.code,
    required this.message,
  });

  /// Where it is: the file, by absolute path, the line and the column.
  final SourceLocation location;

  /// Offset in its file of [subject].
  final int offset;

  /// The code it is on, such as the name nothing declares.
  final String subject;

  /// Its name, such as `undefined_getter`.
  final String code;

  /// What is wrong, as `dart analyze` words it on one line.
  final String message;

  /// The absolute path of its file.
  String get path => location.path;

  /// What makes it the same error once edits moved it.
  CompileErrorIdentity get identity =>
      (path: path, code: code, message: message);

  /// The error as `check_build` tells it for the project at [projectPath]:
  /// `lib/a.dart:12: Undefined name 'b'. …`.
  String shownIn(String projectPath) =>
      '${location.shownIn(projectPath)}: $message';
}
