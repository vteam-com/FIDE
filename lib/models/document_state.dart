import 'package:fide/models/line_column.dart';
import 'package:fide/models/text_offsets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:re_highlight/languages/plaintext.dart';
import 'package:re_highlight/re_highlight.dart';

/// An open document in the editor: its path, content, cursor and dirty flag.
///
/// Immutable; `OpenDocumentsNotifier` replaces it through [copyWith] so
/// everything watching the open documents sees each change. Equal by
/// value, so a provider deriving one notifies only when it changes.
@immutable
class DocumentState {
  final String filePath;
  final String content;
  final TextSelection selection;
  final bool isDirty;

  /// The syntax highlighting language; null to pick it from the file
  /// name.
  final Mode? language;

  /// Whether the user chose to edit this file as plain text although the
  /// editor doesn't support its type.
  final bool asPlainText;

  /// Whether the file's text couldn't be read, too big or not readable as
  /// UTF-8 text: [content] is a placeholder saying so, which must never
  /// be saved over the file.
  final bool isUnreadable;

  /// Creates a document for [filePath].
  const DocumentState({
    required this.filePath,
    this.content = '',
    this.selection = const TextSelection.collapsed(offset: 0),
    this.isDirty = false,
    this.language,
    this.asPlainText = false,
    this.isUnreadable = false,
  });

  /// Returns a copy with the given fields replaced.
  DocumentState copyWith({
    String? content,
    TextSelection? selection,
    bool? isDirty,
  }) {
    return DocumentState(
      filePath: filePath,
      content: content ?? this.content,
      selection: selection ?? this.selection,
      isDirty: isDirty ?? this.isDirty,
      language: language,
      asPlainText: asPlainText,
      isUnreadable: isUnreadable,
    );
  }

  /// A copy shown in the code editor as unhighlighted plain text.
  DocumentState toPlainText() {
    return DocumentState(
      filePath: filePath,
      content: content,
      selection: selection,
      isDirty: isDirty,
      language: langPlaintext,
      asPlainText: true,
      isUnreadable: isUnreadable,
    );
  }

  /// This document at [filePath], where its file moved, highlighted as
  /// [language], its new name's; with [content] when the move rewrote it,
  /// planned from the saved text, which is then its read text, its
  /// selection kept on its lines and columns, as a move rewrites directives
  /// in place; else its text, selection and flags as they were. Shown as
  /// plain text still only when its type stays the same.
  DocumentState movedTo(
    String filePath, {
    required Mode language,
    String? content,
  }) {
    final staysPlain =
        asPlainText && p.extension(filePath) == p.extension(this.filePath);
    return DocumentState(
      filePath: filePath,
      content: content ?? this.content,
      selection: content == null ? selection : _selectionIn(content),
      isDirty: content == null && isDirty,
      language: staysPlain ? this.language : language,
      asPlainText: staysPlain,
      isUnreadable: content == null && isUnreadable,
    );
  }

  /// The selection at the lines and columns it is on in [content]'s
  /// place, in [moved]; an end on [moved]'s last line when its line is
  /// gone, as a move can drop directives, staying near where it was.
  TextSelection _selectionIn(String moved) {
    final lastLine = TextOffsets.positionOf(moved, moved.length).line;
    int movedOffset(int offset) {
      final LineColumn(:line, :column) = TextOffsets.positionOf(
        content,
        offset,
      );
      return TextOffsets.offsetOf(
            moved,
            line.clamp(1, lastLine),
            column: column,
          ) ??
          moved.length;
    }

    return TextSelection(
      baseOffset: movedOffset(selection.baseOffset),
      extentOffset: movedOffset(selection.extentOffset),
    );
  }

  /// Whether [other] is the same document in the same state; the texts
  /// are compared by identity first, as an unchanged document keeps its
  /// text object.
  @override
  bool operator ==(Object other) {
    return other is DocumentState &&
        other.filePath == filePath &&
        other.selection == selection &&
        other.isDirty == isDirty &&
        other.language == language &&
        other.asPlainText == asPlainText &&
        other.isUnreadable == isUnreadable &&
        (identical(other.content, content) || other.content == content);
  }

  /// Hashes the text by its length, so equal documents hash alike without
  /// a pass over the text.
  @override
  int get hashCode => Object.hash(
    filePath,
    content.length,
    selection,
    isDirty,
    language,
    asPlainText,
    isUnreadable,
  );
}
