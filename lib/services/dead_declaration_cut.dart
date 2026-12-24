import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:fide/models/ignore_comment.dart';
import 'package:fide/models/text_edit.dart';
import 'package:fide/models/text_offsets.dart';

/// The cut removing one dead declaration from its file: its documentation,
/// annotations and the suppressions naming it going with it, what may do
/// something staying.
abstract final class DeadDeclarationCut {
  /// The cut removing [node] from [content], its documentation and
  /// annotations included, whole lines; a local variable's initializer
  /// stays as a statement when it may do something, in its place, a
  /// top-level variable or a field going whole. Null for a variable
  /// declared with others.
  static TextEdit? of(AstNode node, String content) {
    var target = node;
    // The initializer kept as a statement, empty when none is
    var kept = '';
    if (node is VariableDeclaration) {
      final list = node.parent;
      if (list is! VariableDeclarationList || list.variables.length > 1) {
        return null;
      }
      switch (list.parent) {
        case final VariableDeclarationStatement statement:
          target = statement;
          final value = node.initializer;
          if (value != null && list.lateKeyword == null && !isInert(value)) {
            kept = '${value.toSource()};';
          }
        case final AstNode declaration
            when declaration is TopLevelVariableDeclaration ||
                declaration is FieldDeclaration:
          target = declaration;
        default:
          return null;
      }
    }
    final lineStart = TextOffsets.lineStartOf(content, target.offset);
    final lineEnd = TextOffsets.lineEndOf(content, target.end);
    // Code after it on its line, or only comments, the tokens tell
    final next = target.endToken.next;
    final codeFollows = next != null && !next.isEof && next.offset < lineEnd;
    final trailing = [
      for (final comment in _commentsFrom(next?.precedingComments))
        if (comment.offset < lineEnd) comment,
    ];
    // A kept initializer, or other code on its lines, stays: only the
    // node's own range goes, a suppression after it on its line losing the
    // unused codes; else a comment after it on its line is its own, going
    // with it
    final linesGo =
        kept.isEmpty &&
        !codeFollows &&
        trailing.every((comment) => comment.end <= lineEnd) &&
        content.substring(lineStart, target.offset).trim().isEmpty;
    final TextEdit cut;
    if (linesGo) {
      cut = TextEdit.wholeLines(content, target.offset, target.end, '');
    } else if (kept.isEmpty || codeFollows || trailing.isEmpty) {
      // A comment running on past its line stays whole
      cut = TextEdit(target.offset, target.end - target.offset, kept);
    } else {
      final last = trailing.last;
      final between = content.substring(target.end, last.offset);
      cut = TextEdit.range(
        target.offset,
        last.end,
        '$kept$between${IgnoreComment.withoutUnusedCodes(last.lexeme)}'
            .trimRight(),
      );
    }
    return _withSuppressionAbove(
      cut,
      content,
      _firstToken(target),
      linesGo: linesGo,
    );
  }

  /// The first token of [node] that is no comment: its first annotation's,
  /// else its first after its documentation.
  static Token _firstToken(AstNode node) => switch (node) {
    AnnotatedNode(:final metadata) when metadata.isNotEmpty =>
      metadata.first.beginToken,
    AnnotatedNode() => node.firstTokenAfterCommentAndMetadata,
    _ => node.beginToken,
  };

  /// The comment [first] and the ones after it, in the order written.
  static Iterable<Token> _commentsFrom(Token? first) sync* {
    for (Token? comment = first; comment != null; comment = comment.next) {
      yield comment;
    }
  }

  /// Whether the comments before [first] come before any code of its
  /// file, where fCheck reads a file's opt-outs.
  static bool _startsFile(Token first) {
    final previous = first.previous;
    return previous == null || previous.type == TokenType.EOF;
  }

  /// [cut], whose node starts at [first], widened to the line above it
  /// when that holds only a suppression: when the node's lines go
  /// ([linesGo]), its codes go with them but a file's fCheck opt-outs,
  /// written before any code of the file, else the unused codes the cut
  /// makes moot; the comment going when it names no other code.
  static TextEdit _withSuppressionAbove(
    TextEdit cut,
    String content,
    Token first, {
    required bool linesGo,
  }) {
    final comments = _commentsFrom(first.precedingComments).toList();
    // The node's own lines start at its first comment, its documentation
    final lineStart = TextOffsets.lineStartOf(content, cut.offset);
    final above = comments.lastWhere(
      (comment) => comment.end < lineStart,
      orElse: () => first,
    );
    if (above == first || IgnoreComment.parse(above.lexeme) == null) {
      return cut;
    }
    final aboveStart = TextOffsets.lineStartOf(content, above.offset);
    if (content.substring(aboveStart, above.offset).trim().isNotEmpty ||
        content.substring(above.end, lineStart).trim().isNotEmpty) {
      return cut;
    }
    final optsOutFile = _startsFile(first);
    final rewritten = IgnoreComment.keeping(
      above.lexeme,
      (code) => linesGo
          ? optsOutFile && code.startsWith(IgnoreComment.fcheckCodePrefix)
          : !IgnoreComment.unusedCodes.contains(code),
    );
    final indent = content.substring(aboveStart, above.offset);
    return TextEdit.range(
      aboveStart,
      cut.offset + cut.length,
      '${rewritten.isEmpty ? '' : '$indent$rewritten\n'}'
      '${content.substring(lineStart, cut.offset)}${cut.replacement}',
    );
  }

  /// Whether evaluating [value] does nothing but give a value: a literal,
  /// a name, or a constant.
  static bool isInert(Expression value) => switch (value) {
    Literal() || Identifier() || FunctionExpression() => true,
    InstanceCreationExpression(:final isConst) => isConst,
    _ => false,
  };
}
