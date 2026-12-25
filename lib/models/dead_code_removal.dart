import 'package:fide/models/source_location.dart';
import 'package:fide/models/text_edit.dart';

/// One piece of dead code to remove from a file: a declaration nothing
/// uses, with what only sets it, or statements nothing reaches.
class DeadCodeRemoval {
  /// Creates the removal, by [cuts], of [name] from the file at [path],
  /// told as [where].
  const DeadCodeRemoval({
    required this.path,
    required this.name,
    required this.where,
    required this.cuts,
    this.named = false,
  });

  /// The project-relative path of its file.
  final String path;

  /// The name of what goes, such as a declaration's.
  final String name;

  /// Where it is, for the summary: `lib/a.dart:3 _unused`.
  final String where;

  /// The [where] of [name] on 1-based [line] of the file at [path]:
  /// `lib/a.dart:3 _unused`.
  static String whereOf(String path, int line, String name) =>
      '${SourceLocation(path, line)} $name';

  /// The edits removing it from its file's text: the declaration, and the
  /// statements and initializers only setting it.
  final List<TextEdit> cuts;

  /// Whether another file naming it keeps it, as fCheck reports dead what
  /// only its own file names; false when the analyzer found it unused in
  /// its whole library.
  final bool named;
}
