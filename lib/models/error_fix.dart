import 'package:fide/models/compile_error.dart';
import 'package:fide/models/fix_stage.dart';
import 'package:fide/models/text_edit.dart';

/// The one fix code is sure of for a compile error, not made yet.
class ErrorFix {
  /// Creates the fix [title] of [error], making [edits] and importing
  /// [imports], in its [stage], writing one of the names [renamed] instead
  /// of the other.
  const ErrorFix(
    this.error, {
    required this.stage,
    required this.title,
    this.edits = const {},
    this.imports = const {},
    this.renamed = const {},
  });

  /// The error of a name two libraries declare: an import causing one is
  /// the wrong one.
  static const String _ambiguousImport = 'ambiguous_import';

  /// The error it fixes.
  final CompileError error;

  /// When it is made.
  final FixStage stage;

  /// What it does, for people, such as `Change 'name' to 'title'`.
  final String title;

  /// The edits it makes, by the absolute path of the file edited.
  final Map<String, List<TextEdit>> edits;

  /// The import directives it adds, by the absolute path of the file they
  /// go in, each where the directives' order puts it.
  final Map<String, String> imports;

  /// The old name and the new one of the declaration whose rename it goes
  /// on with; none for any other fix.
  final Set<String> renamed;

  /// Whether [error], not told before the fix, may come from what it lets
  /// the analysis see rather than from a wrong fix: a right parse or
  /// import shows it more code, a parameter renamed breaks the calls still
  /// on its old name.
  bool mayReveal(CompileError error) => stage.revealsErrors
      ? error.code != _ambiguousImport
      : renamed.any((name) => error.message.contains("'$name'"));

  /// The absolute paths of the files it changes.
  Set<String> get paths => {...edits.keys, ...imports.keys};

  /// What it does and where in the project at [projectPath]:
  /// `lib/a.dart:12: Change 'name' to 'title'`.
  String shownIn(String projectPath) =>
      '${error.location.shownIn(projectPath)}: $title';
}
