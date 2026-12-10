import 'package:code_forge/code_forge.dart';
import 'package:fide/panels/center/editor/editor_folding.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('toggles every region between folded and expanded', () {
    final folding = EditorFolding(CodeForgeController()..text = 'a\nb\n');
    expect(folding.regionsExpanded, isTrue);

    folding.toggleAll();
    expect(folding.regionsExpanded, isFalse);

    folding.toggleAll();
    expect(folding.regionsExpanded, isTrue);
  });
}
