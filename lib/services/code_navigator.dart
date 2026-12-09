import 'package:fide/models/search_result.dart';

/// Finds, through the resolved analysis of a project, where a declaration
/// is used, what a function calls and where a name is declared.
abstract interface class CodeNavigator {
  /// Uses of the declaration starting at 1-based [line] and [column] of
  /// [filePath], outside the declaration itself, in file then source order.
  ///
  /// Throws when the analysis can't start, the file can't be analyzed or
  /// no declaration starts there (e.g. unsaved edits moved it), and when a
  /// newer [find] is asked before this one starts: only the latest find is
  /// worth computing.
  Future<List<SearchResult>> find({
    required String filePath,
    required int line,
    required int column,
  });

  /// What the function or method starting at 1-based [line] and [column]
  /// of [filePath] calls that the project declares: the functions,
  /// methods, constructors and explicit getters and setters it calls or
  /// tears off, each once, in the order first named, as the place each is
  /// declared (a class for its implicit constructor).
  ///
  /// Throws as [find] does.
  Future<List<SearchResult>> callees({
    required String filePath,
    required int line,
    required int column,
  });

  /// Where the project declares what the name at the caret [offset] of
  /// [filePath] refers to (Go to Definition), as the place of its name:
  /// a class, constructor, function, method, field, variable, parameter
  /// or import prefix. [content] is the file's text as the editor shows
  /// it, unsaved edits included, which is analyzed instead of the file.
  ///
  /// Throws, saying why, when no name is at [offset] or the project
  /// doesn't declare it (such as a Flutter class), and as [find] does.
  Future<SearchResult> definition({
    required String filePath,
    required int offset,
    required String content,
  });
}
