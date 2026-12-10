import 'package:code_forge/code_forge.dart';
import 'package:fide/panels/center/editor/editor_navigator.dart';
import 'package:fide/services/reference_finder.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A reference finder never reached: the file is no Dart file.
class _UnusedFinder implements ReferenceFinder {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  late CodeForgeController code;
  late EditorNavigator navigator;

  setUp(() {
    code = CodeForgeController()..text = 'first\nsecond line\nthird\n';
    navigator = EditorNavigator(code, () => true);
  });

  test('select puts the caret at the line and column', () {
    expect(navigator.select(2, column: 3), isTrue);

    expect(code.selection, const TextSelection.collapsed(offset: 8));
  });

  test('select refuses a line the text lacks', () {
    code.selection = const TextSelection.collapsed(offset: 1);

    expect(navigator.select(40), isFalse);
    expect(code.selection.baseOffset, 1);
  });

  test('select refuses while the text loads or is empty', () {
    code.text = '${EditorNavigator.loadingPrefix}…';
    expect(navigator.select(1), isFalse);

    code.text = '';
    expect(navigator.select(1), isFalse);
  });

  test('openDefinition reads Dart files only', () async {
    expect(
      await navigator.openDefinition(
        _UnusedFinder(),
        '/p/README.md',
        <T>(_) => throw UnimplementedError(),
      ),
      'Go to Definition reads Dart files only',
    );
  });
}
