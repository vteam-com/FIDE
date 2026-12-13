import 'package:fide/constants/constants.dart';
import 'package:fide/models/code_references.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/panels/right/ai_reply_text.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/code_references_provider.dart';
import 'package:flutter/widgets.dart' as widgets;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Where the reply's file reference points.
const SourceLocation _place = SourceLocation('/project/lib/cart.dart', 12);

/// A reply naming one file, alone, so tapping it taps its link.
const String _reply = '`lib/cart.dart`';

void main() {
  /// Pumps [reply], its code spans linked when [linksCode], and returns
  /// the container.
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    String reply = _reply,
    bool linksCode = true,
  }) async {
    final container = ProviderContainer(
      overrides: [
        codeReferencesProvider.overrideWith(
          (ref, _) async => const CodeReferences({'lib/cart.dart': _place}),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: AiReplyText(reply: reply, linksCode: linksCode),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  /// The style of the text span reading [text].
  TextStyle? styleOf(WidgetTester tester, String text) {
    TextStyle? found;
    for (final rich in tester.widgetList<widgets.RichText>(
      find.byType(widgets.RichText),
    )) {
      rich.text.visitChildren((span) {
        if (span is TextSpan && span.text == text) found = span.style;
        return found == null;
      });
    }
    return found;
  }

  testWidgets('a code span naming a place opens it, styled as a link', (
    tester,
  ) async {
    final container = await pump(tester);

    final style = styleOf(tester, 'lib/cart.dart');
    expect(style?.decoration, TextDecoration.underline);
    await tester.tap(find.byType(widgets.RichText).first);
    await tester.pump(AppDuration.editorScroll);

    expect(container.read(selectedFileProvider)?.path, _place.path);
  });

  testWidgets('a reply streaming in is not linked', (tester) async {
    await pump(tester, linksCode: false);

    expect(
      styleOf(tester, 'lib/cart.dart')?.decoration,
      isNot(TextDecoration.underline),
    );
  });
}
