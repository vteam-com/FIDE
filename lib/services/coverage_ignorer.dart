import 'package:analyzer/dart/ast/ast.dart';
import 'package:fide/models/dart_parse.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/services/file_content_reader.dart';

/// Leaves declarations out of the coverage report, by code alone: wraps
/// each, its doc comment and annotations included, between the
/// `// coverage:ignore-start` and `// coverage:ignore-end` comments
/// `flutter test` reads, so the report, here and in any other tool,
/// counts none of its lines; the coverage card counts the places.
class CoverageIgnorer {
  /// Creates the ignorer reading the files with [reader].
  const CoverageIgnorer({required this.reader});

  /// The comment starting code the report leaves out.
  static const String startComment = '// coverage:ignore-start';

  /// The comment ending code the report leaves out.
  static const String endComment = '// coverage:ignore-end';

  /// Reads the files whose declarations are wrapped.
  final FileContentReader reader;

  /// The new content of each file of [declarations], each a file's path
  /// and the 1-based line a declaration's name is on, with those
  /// declarations wrapped; a line declaring nothing, or a declaration
  /// already wrapped, is left as it is.
  Future<Map<String, String>> plan(
    Iterable<({String path, int line})> declarations,
  ) async {
    final linesByPath = <String, Set<int>>{};
    for (final (:path, :line) in declarations) {
      (linesByPath[path] ??= {}).add(line);
    }
    return {
      for (final MapEntry(key: path, value: lines) in linesByPath.entries)
        path: ?_wrapped(await reader.read(path), lines),
    };
  }

  /// [content] with the declarations whose name is on one of [lines]
  /// wrapped; null when there is none to wrap.
  static String? _wrapped(String content, Set<int> lines) {
    final unit = parseDart(content).unit;
    int lineAt(int offset) => unit.lineInfo.getLocation(offset).lineNumber;
    int lineStart(int offset) =>
        unit.lineInfo.getOffsetOfLine(lineAt(offset) - 1);
    final edits = <TextEdit>[];
    for (final declaration in _declarations(unit)) {
      final first = declaration.firstTokenAfterCommentAndMetadata.offset;
      if (!lines.contains(lineAt(first))) continue;
      final start = lineStart(declaration.offset);
      final before = content.substring(0, start).trimRight();
      if (before.endsWith(startComment)) continue;
      final indent = content
          .substring(start, declaration.offset)
          .replaceAll(RegExp(r'\S.*'), '');
      final lineEnd = content.indexOf('\n', declaration.end);
      final end = lineEnd < 0 ? content.length : lineEnd;
      edits
        ..add(TextEdit.insert(start, '$indent$startComment\n'))
        ..add(TextEdit.insert(end, '\n$indent$endComment'));
    }
    return edits.isEmpty ? null : TextEdit.applyAll(content, edits);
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
