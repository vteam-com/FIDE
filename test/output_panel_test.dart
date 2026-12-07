import 'dart:io';

import 'package:fide/constants/constants.dart';
import 'package:fide/models/ai_action.dart';
import 'package:fide/widget_services/output_panel.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  /// Shows an [OutputPanel] of [text], cleared by [onClear] and fixed by
  /// [onFixBuild].
  Future<void> show(
    WidgetTester tester,
    String text, {
    VoidCallback? onClear,
    VoidCallback? onFixBuild,
  }) => tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: OutputPanel(
            title: 'Output',
            isExpanded: true,
            text: text,
            onClear: onClear ?? () {},
            onFixBuild: onFixBuild,
          ),
        ),
      ),
    ),
  );

  testWidgets('every output offers to clear it', (tester) async {
    var clears = 0;
    await show(tester, 'done', onClear: () => clears++);

    await tester.tap(find.byTooltip('Clear output').hitTestable());

    expect(clears, 1);
  });

  testWidgets('offers Fix with AI only when the output can be fixed', (
    tester,
  ) async {
    await show(tester, 'error');
    expect(find.byTooltip(AiAction.fixBuild.label), findsNothing);

    var fixes = 0;
    await show(tester, 'error', onFixBuild: () => fixes++);
    await tester.tap(find.byTooltip(AiAction.fixBuild.label).hitTestable());

    expect(fixes, 1);
  });

  /// The paragraphs showing the panel's text, one per block of lines.
  List<RenderParagraph> paragraphs(WidgetTester tester) => [
    for (final element
        in find
            .descendant(
              of: find.byType(SelectionArea),
              matching: find.byType(RichText),
            )
            .evaluate())
      element.renderObject! as RenderParagraph,
  ];

  /// The panel's text as its paragraphs show it, one block after another.
  String shown(WidgetTester tester) =>
      [for (final block in paragraphs(tester)) block.text.toPlainText()]
          .join('\n');

  /// [count] numbered lines, from [first], each ending with a newline.
  String numbered(int first, int count) =>
      [for (var n = first; n < first + count; n++) 'line $n\n'].join();

  /// The link spans of the panel's text, by their text.
  Map<String, TapGestureRecognizer> links(WidgetTester tester) {
    final found = <String, TapGestureRecognizer>{};
    for (final block in paragraphs(tester)) {
      block.text.visitChildren((span) {
        if (span is TextSpan && span.recognizer is TapGestureRecognizer) {
          found[span.text!] = span.recognizer! as TapGestureRecognizer;
        }
        return true;
      });
    }
    return found;
  }

  testWidgets('links references in appended text, keeping earlier links', (
    tester,
  ) async {
    final folder = Directory.systemTemp.createTempSync('output_panel_');
    addTearDown(() => folder.deleteSync(recursive: true));
    final first = '${folder.path}/a.dart';
    final second = '${folder.path}/b.dart';
    File(first).writeAsStringSync('');
    File(second).writeAsStringSync('');

    final before = 'error at $first:3:5\n';
    await show(tester, before);
    final firstLink = links(tester)['$first:3:5'];
    expect(firstLink, isNotNull);

    await show(tester, '${before}error at $second:7\n');

    final after = links(tester);
    expect(after.keys, ['$first:3:5', '$second:7']);
    expect(identical(after['$first:3:5'], firstLink), isTrue);
  });

  testWidgets('links again a text that does not extend the old one', (
    tester,
  ) async {
    final folder = Directory.systemTemp.createTempSync('output_panel_');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = '${folder.path}/a.dart';
    File(file).writeAsStringSync('');

    await show(tester, 'old line\nerror at $file:3\n');
    final link = links(tester)['$file:3'];

    await show(tester, 'error at $file:3\nnew line\n');

    // The same place keeps its recognizer at its new offset
    expect(identical(links(tester)['$file:3'], link), isTrue);
  });

  testWidgets('reads left to right whatever the locale', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: OutputPanel(
                title: 'Output',
                isExpanded: true,
                text: 'lib/a.dart:1: error\n',
                onClear: () {},
              ),
            ),
          ),
        ),
      ),
    );

    expect(paragraphs(tester), isNotEmpty);
    for (final block in paragraphs(tester)) {
      expect(block.textDirection, TextDirection.ltr);
      expect(block.textAlign, TextAlign.left);
    }
  });

  testWidgets('lays out again only the blocks a change touched', (
    tester,
  ) async {
    await show(tester, numbered(0, AppMetric.outputLogMaxLines));
    final before = paragraphs(tester);
    expect(before.length, greaterThan(2));
    final middle = before[before.length ~/ 2];

    // The log drops its oldest lines as new ones stream in
    await show(
      tester,
      numbered(AppMetric.outputBlockLines, AppMetric.outputLogMaxLines),
    );

    expect(
      shown(tester),
      numbered(
        AppMetric.outputBlockLines,
        AppMetric.outputLogMaxLines,
      ).trimRight(),
    );
    expect(paragraphs(tester), contains(same(middle)));
    expect(middle.debugNeedsLayout, isFalse);
  });
}
