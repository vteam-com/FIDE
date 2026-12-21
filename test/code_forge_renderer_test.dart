import 'package:code_forge/code_forge.dart';
import 'package:fide/panels/center/editor/code_forge_renderer.dart';
import 'package:fide/panels/center/editor/no_hover_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test_support.dart';

void main() {
  testWidgets('closes CodeForge\'s hover card as it opens', (tester) async {
    await pumpApp(
      tester,
      // CodeForge's caret blinks for ever, as in the editor
      TickerMode(
        enabled: false,
        child: NoHoverCard(
          child: CodeForge(
            controller: CodeForgeController(),
            initialText: 'final a = 1;',
          ),
        ),
      ),
    );
    await tester.pump();

    // Read by name from CodeForge's private renderer: a CodeForge release
    // renaming them fails here
    final context = tester.element(find.byType(NoHoverCard));
    final hover = CodeForgeRenderer.hoverOf(context)!;
    expect(CodeForgeRenderer.caretOf(context), isNotNull);

    hover.value = (Offset.zero, {'line': 0, 'character': 0});

    expect(hover.value, isNull);

    // CodeForge loads its font, which asks for a relayout once loaded
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  });
}
