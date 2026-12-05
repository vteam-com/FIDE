import 'dart:io';

import 'package:fide/models/dart_package_config.dart';
import 'package:fide/services/preview_type_resolver.dart';
import 'package:fide/services/widget_test_generator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory project;
  late String lib;
  late String path;

  setUp(() {
    project = Directory.systemTemp.createTempSync('fide_widget_tests_');
    File(p.join(project.path, 'pubspec.yaml')).writeAsStringSync('name: app\n');
    lib = p.join(project.path, 'lib');
    path = p.join(lib, 'widgets', 'badge.dart');
  });
  tearDown(() => project.deleteSync(recursive: true));

  /// Generates the tests of [content], the file at [path].
  WidgetTestGeneration generate(String content) {
    final resolver = PreviewTypeResolver(
      packages: DartPackageConfig(
        libFolders: {'app': lib, 'flutter': '/sdk/packages/flutter/lib'},
        flutterRoot: '/sdk',
      ),
      projectFiles: [path],
      contents: {path: content},
    );
    return const WidgetTestGenerator().generate(project.path, path, resolver);
  }

  const badge = '''
import 'package:flutter/material.dart';
import '../models/size.dart';

class Badge extends StatelessWidget {
  const Badge({super.key, required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Text(label);
}
''';

  test('writes a test pumping each widget in its mirror under test', () {
    final generation = generate(badge);

    expect(
      generation.path,
      p.join(project.path, 'test', 'widgets', 'badge_test.dart'),
    );
    expect(generation.added, ['Badge']);
    expect(generation.content, contains("testWidgets('Badge builds'"));
    expect(
      generation.content,
      contains("Scaffold(body: const Badge(label: 'Label'))"),
    );
    expect(
      generation.content,
      contains('expect(find.byType(Badge), findsOneWidget);'),
    );
    expect(
      generation.content,
      contains("import 'package:app/widgets/badge.dart';"),
    );
    expect(
      generation.content,
      contains("import 'package:app/models/size.dart';"),
    );
    expect(
      generation.content,
      contains("import 'package:flutter_test/flutter_test.dart';"),
    );
  });

  test('adds only the widgets its test file does not test yet', () {
    final test = File(generate(badge).path)..createSync(recursive: true);
    test.writeAsStringSync('''
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Badge builds', (tester) async {});
}
''');

    final generation = generate('''
$badge
class Chip extends StatelessWidget {
  const Chip({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox();
}
''');

    expect(generation.added, ['Chip']);
    expect("'Badge builds'".allMatches(generation.content), hasLength(1));
    expect(generation.content, contains("testWidgets('Chip builds'"));
  });

  test('writes beside a mirror whose main is no block', () {
    File(generate(badge).path)
      ..createSync(recursive: true)
      ..writeAsStringSync('void main() => print(1);\n');

    final generation = generate(badge);

    expect(p.basename(generation.path), 'badge_widget_test.dart');
    expect(generation.added, ['Badge']);
  });
}
