import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:fide/services/file_content_reader.dart';

/// A file whose declarations Ignore in Coverage wraps: its new [content],
/// and where each 1-based line the report still counts [moved], those left
/// out missing.
typedef CoverageIgnorePlan = ({String content, Map<int, int> moved});

/// Leaves declarations out of the coverage report, by code alone: wraps
/// each, its doc comment and annotations included, between the
/// `// coverage:ignore-start` and `// coverage:ignore-end` comments
/// `flutter test` reads, so the report, here and in any other tool,
/// counts none of its lines; the coverage card counts the places.
class CoverageIgnorer {
  /// Creates the ignorer reading the files with [reader].
  const CoverageIgnorer({required this.reader});

  /// The comments wrapping a declaration adds, each on its own line.
  static const int _commentsAdded = 2;

  /// The comment starting code the report leaves out.
  static const String startComment = '// coverage:ignore-start';

  /// The comment ending code the report leaves out.
  static const String endComment = '// coverage:ignore-end';

  /// Reads the files whose declarations are wrapped.
  final FileContentReader reader;

  /// The plan of each file of [declarations], each a file's path
  /// and the 1-based line a declaration's name is on, with those
  /// declarations wrapped; a line declaring nothing, or a declaration
  /// already wrapped, is left as it is.
  Future<Map<String, CoverageIgnorePlan>> plan(
    Iterable<({String path, int line})> declarations,
  ) async {
    final linesByPath = <String, Set<int>>{};
    for (final (:path, :line) in declarations) {
      (linesByPath[path] ??= {}).add(line);
    }
    return {
      for (final MapEntry(key: path, value: lines) in linesByPath.entries)
        path: ?_wrapped(await reader.readToEdit(path), lines),
    };
  }

  /// [content] with the declarations whose name is on one of [lines]
  /// wrapped; null when there is none to wrap.
  static CoverageIgnorePlan? _wrapped(String content, Set<int> lines) {
    final unit = parseDart(content).unit;
    final edits = <TextEdit>[];
    // The first and last line of each declaration wrapped
    final wrapped = <(int, int)>[];
    for (final declaration in _declarations(unit)) {
      final first = declaration.firstTokenAfterCommentAndMetadata.offset;
      if (!lines.contains(unit.lineInfo.lineAt(first))) continue;
      final start = TextOffsets.lineStartOf(content, declaration.offset);
      final before = content.substring(0, start).trimRight();
      if (before.endsWith(startComment)) continue;
      final indent = TextOffsets.indentOf(content, declaration.offset);
      final end = TextOffsets.lineEndOf(content, declaration.end);
      edits
        ..add(TextEdit.insert(start, '$indent$startComment\n'))
        ..add(TextEdit.insert(end, '\n$indent$endComment'));
      wrapped.add((
        unit.lineInfo.lineAt(start),
        unit.lineInfo.lineAt(declaration.end),
      ));
    }
    if (edits.isEmpty) return null;
    final moved = <int, int>{};
    for (var line = 1; line <= unit.lineInfo.lineCount; line++) {
      if (wrapped.any((span) => span.$1 <= line && line <= span.$2)) continue;
      // Each declaration above got a comment before and one after
      moved[line] =
          line +
          wrapped.where((span) => span.$2 < line).length * _commentsAdded;
    }
    return (content: TextEdit.applyAll(content, edits), moved: moved);
  }

  /// The declarations of [unit] that can be left out: its top-level ones
  /// and the members of its classes, mixins, enums and extensions.
  static Iterable<AnnotatedNode> _declarations(CompilationUnit unit) sync* {
    for (final declaration in unit.declarations) {
      yield declaration;
      yield* membersOf(declaration);
    }
  }
}
