import 'dart:io';

import 'package:fide/services/coverage_harness.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory project;

  setUp(() {
    project = Directory.systemTemp.createTempSync('fide_harness_');
  });
  tearDown(() => project.deleteSync(recursive: true));

  /// Writes [content] at the project-relative [path].
  void write(String path, String content) => File(p.join(project.path, path))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  test('imports every library the Dart VM loads, leaving out part files, '
      'generated code and what imports web-only libraries', () {
    write('pubspec.yaml', 'name: app\n');
    write('lib/a.dart', "part 'a_part.dart';\n");
    write('lib/a_part.dart', "part of 'a.dart';\n");
    write('lib/src/b.dart', 'int b() => 1;\n');
    write('lib/web.dart', "import 'dart:js_interop';\n");
    write('lib/uses_web.dart', "import 'package:app/web.dart';\n");
    write('lib/uses_uses_web.dart', "import 'uses_web.dart';\n");
    write('lib/c.g.dart', 'int c() => 1;\n');

    final path = const CoverageHarness().write(project.path);

    expect(path, CoverageHarness.pathIn(project.path));
    final imports = [
      for (final line in File(path!).readAsLinesSync())
        if (line.startsWith("import 'package:app/")) line,
    ];
    expect(imports, [
      "import 'package:app/a.dart';",
      "import 'package:app/src/b.dart';",
    ]);
  });

  test('writes nothing without a package name', () {
    write('lib/a.dart', 'int a() => 1;\n');

    expect(const CoverageHarness().write(project.path), isNull);
    expect(File(CoverageHarness.pathIn(project.path)).existsSync(), isFalse);
  });
}
