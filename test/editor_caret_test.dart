import 'package:fide/models/editor_caret.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const lineText = '  final total = gallery.count();';
  const lineOffset = 100;

  EditorCaret caretAt(int index, {String selected = ''}) => EditorCaret.at(
    filePath: '/p/lib/a.dart',
    line: 3,
    lineText: lineText,
    lineOffset: lineOffset,
    caretColumn: index + 1,
    selectionStart: lineOffset + index,
    selected: selected,
  );

  test('is on the name the caret is in, from its start', () {
    final caret = caretAt(lineText.indexOf('count') + 2);
    expect(caret.name, 'count');
    expect(caret.column, lineText.indexOf('count') + 1);
    expect(caret.offset, lineOffset + lineText.indexOf('count'));
  });

  test('is on the name the caret is just past', () {
    expect(
      caretAt(lineText.indexOf('gallery') + 'gallery'.length).name,
      'gallery',
    );
  });

  test('is on nothing between names', () {
    expect(caretAt(lineText.indexOf('=') + 1).name, isEmpty);
  });

  test('is on the text selected on one line, not across lines', () {
    final start = lineText.indexOf('gallery');
    expect(caretAt(start, selected: 'gallery.count').name, 'gallery.count');
    expect(caretAt(start, selected: 'a\nb').name, 'gallery');
  });

  test('two carets on the same name are equal', () {
    final start = lineText.indexOf('total');
    expect(caretAt(start), caretAt(start + 2));
  });
}
