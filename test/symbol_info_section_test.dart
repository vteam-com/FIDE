import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/panels/right/symbol_info_section.dart';
import 'package:fide/providers/app_providers.dart';
import 'package:fide/providers/outline_controller.dart';
import 'package:fide/providers/reference_finder_provider.dart';
import 'package:fide/providers/ui_state_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_reference_finder.dart';
import 'test_files.dart';
import 'widget_test_support.dart';

/// The line [content] of [path], marking [name] in it.
SearchResult _place(String path, String content, String name) {
  final start = content.indexOf(name);
  return SearchResult(
    location: SourceLocation(path, 1),
    lineContent: content,
    matchStart: start,
    matchEnd: start + name.length,
  );
}

void main() {
  final folder = useTempDir('symbol_info_');
  late String path;

  setUp(() {
    path = '${folder().path}/a.dart';
    File(path)
        .writeAsStringSync('class A {\n  void run() {}\n}\n\nclass B {}\n');
  });

  /// Shows the section about what the cursor, on [line] of the file, is
  /// in, the finder answering [calls]; returns its provider container.
  Future<ProviderContainer> pump(
    WidgetTester tester,
    int line, {
    List<SearchResult> calls = const [],
  }) async {
    final container = ProviderContainer(
      overrides: [
        referenceFinderProvider.overrideWithValue(
          FakeReferenceFinder(
            references: [_place('/p/lib/home.dart', 'a.run();', 'run')],
            calls: calls,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.runAsync(
      () => container.read(openDocumentsProvider.notifier).open(path),
    );
    await pumpApp(
      tester,
      SingleChildScrollView(
        child: Consumer(
          builder: (_, ref, _) {
            final node = ref.watch(outlineControllerProvider(path)).selected;
            return node == null
                ? const SizedBox()
                : SymbolInfoSection(path: path, node: node);
          },
        ),
      ),
      container: container,
    );
    await tester.pump();
    container.read(editorCursorLineProvider.notifier).set(line);
    // Past the debounce of the callers lookup
    await tester.pumpAndSettle(AppDuration.updateDebounce * 2);
    return container;
  }

  testWidgets('a method lists its callers and calls, named with its '
      'class', (tester) async {
    await pump(
      tester,
      2,
      calls: [_place('/p/lib/b.dart', 'void helper() {}', 'helper')],
    );

    expect(find.text('A.run'), findsOneWidget);
    expect(find.text('Callers'), findsOneWidget);
    expect(find.text('a.run();'), findsOneWidget);
    expect(find.text('Calls'), findsOneWidget);
    expect(find.text('void helper() {}'), findsOneWidget);
  });

  testWidgets('a method calling nothing of the project says so', (
    tester,
  ) async {
    await pump(tester, 2);

    expect(find.text('Calls nothing the project declares'), findsOneWidget);
  });

  testWidgets('a class lists its callers only', (tester) async {
    await pump(tester, 5);

    expect(find.text('B'), findsOneWidget);
    expect(find.text('Callers'), findsOneWidget);
    expect(find.text('Calls'), findsNothing);
  });
}
