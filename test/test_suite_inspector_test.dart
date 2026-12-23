import 'dart:io';

import 'package:fide/services/test_suite_inspector.dart';
import 'package:flutter_test/flutter_test.dart';

import 'disk_services.dart';
import 'test_files.dart';

void main() {
  final project = useTempDir('fide_tests_');

  /// Writes [content] to [path] under the project.
  void write(String path, String content) =>
      writeFile('${project().path}/$path', content);

  test('null without a test folder', () async {
    expect(
      await const TestSuiteInspector(diskWalker).inspect(project().path),
      isNull,
    );
  });

  test('sorts tests into unit and widget tests', () async {
    write('test/model_test.dart', "void main() => test('adds', () {});");
    write(
      'test/ui/button_test.dart',
      "void main() {\n  testWidgets('taps', (t) async {});\n}",
    );
    write('test/helpers.dart', '// shared');
    Directory('${project().path}/integration_test').createSync();

    final suite = (await const TestSuiteInspector(diskWalker)
        .inspect(project().path))!;

    expect(suite.unitTests, ['test/model_test.dart']);
    expect(suite.widgetTests, ['test/ui/button_test.dart']);
    expect(suite.otherFiles, ['test/helpers.dart']);
    expect(suite.hasIntegrationTests, isTrue);
    expect(suite.reportLines, contains('  ⚠️ test/helpers.dart'));
  });
}
