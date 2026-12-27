import 'dart:isolate';

import 'package:fide/models/dart_imports.dart';
import 'package:fide/models/preview_scan.dart';
import 'package:fide/services/mirror_test.dart';
import 'package:fide/services/preview_generator.dart';
import 'package:fide/services/preview_sampler.dart';
import 'package:fide/services/preview_type_resolver.dart';
import 'package:fide/services/project_config_reader.dart';

/// What [WidgetTestGenerator.generate] made: the test file and its new
/// content, the widgets it now tests, and those it couldn't build.
typedef WidgetTestGeneration = ({
  String path,
  String content,
  List<String> added,
  List<PreviewSkip> skipped,
});

/// Writes a widget test for each widget of a file that has none, by code
/// alone, without AI: the test pumps the widget, built as its preview is
/// ([PreviewSampler] picks a sample for each argument it requires, inside
/// the scopes the app provides), and checks it builds.
///
/// The tests go in the file's mirror under `test/`, such as
/// `test/widgets/card_test.dart` for `lib/widgets/card.dart`, created or
/// added to; when that file's `main` is no block, in a `_widget_test.dart`
/// beside it. A widget already tested this way is skipped, so a second run
/// adds only the new ones.
class WidgetTestGenerator {
  /// Creates the generator.
  const WidgetTestGenerator();

  /// The name of the function providing the app's scopes in a test file.
  static const String _scopesName = '_widgetScopes';

  /// What a test file added beside a mirror file whose `main` is no block
  /// ends with.
  static const String _besideSuffix = '_widget_test.dart';

  /// The directives every widget test needs.
  static const List<String> _testImports = [
    "import 'package:flutter/material.dart';",
    "import 'package:flutter_test/flutter_test.dart';",
  ];

  /// Adds the tests of the widgets of the file at [path] to its test file
  /// in the project at [projectPath], in a background isolate reading the
  /// project's files; nothing is written.
  Future<WidgetTestGeneration> generateFile({
    required String projectPath,
    required String path,
  }) => Isolate.run(() async {
    final resolver = await PreviewTypeResolver.ofProjectLib(projectPath);
    return const WidgetTestGenerator().generate(projectPath, path, resolver);
  });

  /// Adds the tests of the widgets of the file at [path] of the project at
  /// [projectPath], whose libraries [resolver] reads, to its test file.
  WidgetTestGeneration generate(
    String projectPath,
    String path,
    PreviewTypeResolver resolver,
  ) {
    final (path: testPath, :content) = MirrorTest.of(
      projectPath,
      path,
      besideSuffix: _besideSuffix,
    );
    final scan = resolver.scanOf(path);
    final sampled = <String>{};
    final hasScopes = content.contains('Widget $_scopesName(');
    final wrapper = hasScopes
        ? null
        : PreviewGenerator.scopesWrapper(path, resolver, sampled);
    final scoped = hasScopes || wrapper != null;
    final tests = <String>[];
    final added = <String>[];
    final skipped = <PreviewSkip>[];
    for (final widget in scan.widgets) {
      if (content.contains("'${_testName(widget.name)}'")) continue;
      final sampler = PreviewSampler(resolver, target: path);
      final call = sampler.build(widget);
      if (call == null) {
        skipped.add((widget: widget.name, type: sampler.missing ?? ''));
        continue;
      }
      sampled.addAll(sampler.imports);
      added.add(widget.name);
      tests.add(_testOf(widget, scoped ? '$_scopesName($call)' : call));
    }
    if (tests.isEmpty) {
      return (path: testPath, content: content, added: added, skipped: skipped);
    }
    var written = MirrorTest.withTests(content, tests.join('\n'));
    if (wrapper != null) written = _withScopes(written, wrapper);
    final package = ProjectConfigReader.packageNameIn(projectPath) ?? '';
    String uriFor(String uri, {String declaredIn = ''}) => movedImportUri(
      uri,
      declaredIn: declaredIn.isEmpty ? path : declaredIn,
      from: testPath,
      projectPath: projectPath,
      packageName: package,
    );
    final library = _libraryOf(scan, path);
    final directives = [
      ..._testImports,
      "import '${uriFor(library)}';",
      for (final directive in resolver.scanOf(library).imports)
        directive.rewritten((uri) => uriFor(uri, declaredIn: library)),
      for (final uri in sampled) "import '${uriFor(uri)}';",
    ];
    for (final directive in directives) {
      if (!written.contains(directive)) {
        written = withDirective(written, directive);
      }
    }
    return (path: testPath, content: written, added: added, skipped: skipped);
  }

  /// The library the file at [path], scanned as [scan], belongs to: the
  /// file itself, or the library a part file names by a relative URI.
  static String _libraryOf(PreviewScan scan, String path) =>
      switch (scan.partOf) {
        final uri? => relativeFileOfUri(uri, from: path) ?? path,
        null => path,
      };

  /// The test pumping [pumped], the code building [widget], and checking
  /// it builds.
  static String _testOf(PreviewClass widget, String pumped) =>
      "  testWidgets('${_testName(widget.name)}', (tester) async {\n"
      '    await tester.pumpWidget(\n'
      '      MaterialApp(home: Scaffold(body: $pumped)),\n'
      '    );\n'
      '    ${widget.typeParameters.isEmpty ? 'expect(find.byType(${widget.name}), findsOneWidget);' : 'expect(tester.takeException(), isNull);'}\n'
      '  });\n';

  /// [written] ending with the function providing the app's scopes, whose
  /// body is [wrapper].
  static String _withScopes(String written, String wrapper) =>
      '${written.trimRight()}\n\n'
      '/// Provides the scopes the app provides to its widgets, which the\n'
      '/// widgets tested here read.\n'
      'Widget $_scopesName(Widget child) =>$wrapper;\n';

  /// The name of the test pumping the widget [widget].
  static String _testName(String widget) => '$widget builds';
}
