import 'package:fide/models/dart_imports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('packageUriOf names a lib file with slashes on every platform', () {
    expect(
      packageUriOf('demo', p.join('l10n', 'app_localizations.dart')),
      'package:demo/l10n/app_localizations.dart',
    );
    expect(packageUriOf('demo', 'main.dart'), 'package:demo/main.dart');
  });

  test('relativeUriOf is the URI a file imports another with', () {
    final from = p.join('p', 'lib', 'a', 'b.dart');
    expect(
      relativeUriOf(p.join('p', 'lib', 'c', 'd.dart'), from: from),
      '../c/d.dart',
    );
    expect(
      relativeUriOf(p.join('p', 'lib', 'a', 'e.dart'), from: from),
      'e.dart',
    );
  });

  test('withImport adds an import once, in package order', () {
    const content = "import 'package:a/a.dart';\nimport 'package:c/c.dart';\n";
    final added = withImport(
      content,
      'package:b/b.dart',
      isImported: (uri) => uri == 'package:b/b.dart',
    );

    expect(
      added,
      "import 'package:a/a.dart';\nimport 'package:b/b.dart';\n"
      "import 'package:c/c.dart';\n",
    );
    expect(
      withImport(
        added,
        'package:b/b.dart',
        isImported: (uri) => uri == 'package:b/b.dart',
      ),
      added,
    );
  });

  test('withImport keeps dart, package, then relative imports in order', () {
    const content = "import 'dart:io';\n\nimport 'a.dart';\n\nclass A {}\n";

    expect(
      withImport(content, 'package:b/b.dart', isImported: (_) => false),
      "import 'dart:io';\n\nimport 'package:b/b.dart';\nimport 'a.dart';\n"
      '\nclass A {}\n',
    );
  });

  test('withDirective adds a part after the other directives', () {
    const content = "import 'dart:io';\n\nclass A {}\n";

    expect(
      withDirective(content, "part 'a.b.dart';"),
      "import 'dart:io';\npart 'a.b.dart';\n\nclass A {}\n",
    );
  });

  test('compareDirectiveLines sorts dart, package, then relative URIs', () {
    final lines = [
      "import 'b.dart';",
      "import 'package:a/a.dart';",
      "import 'dart:io';",
    ]..sort(compareDirectiveLines);

    expect(lines, [
      "import 'dart:io';",
      "import 'package:a/a.dart';",
      "import 'b.dart';",
    ]);
  });

  test('projectFileOfUri finds a relative or own package file', () {
    final project = p.join('/work', 'app');
    final from = p.join(project, 'lib', 'screens', 'home.part.dart');
    expect(
      projectFileOfUri('home.dart', from: from, projectPath: project),
      p.join(project, 'lib', 'screens', 'home.dart'),
    );
    expect(
      projectFileOfUri(
        'package:app/screens/home.dart',
        from: from,
        projectPath: project,
        packageName: 'app',
      ),
      p.join(project, 'lib', 'screens', 'home.dart'),
    );
    expect(
      projectFileOfUri(
        'package:other/home.dart',
        from: from,
        projectPath: project,
        packageName: 'app',
      ),
      isNull,
    );
    expect(
      projectFileOfUri('dart:core', from: from, projectPath: project),
      isNull,
    );
  });

  test('projectPathOfUri finds a project-relative file', () {
    expect(
      projectPathOfUri('../a.dart', from: 'lib/screens/home.dart'),
      'lib/a.dart',
    );
    expect(
      projectPathOfUri(
        'package:app/src/a.dart',
        from: 'test/a_test.dart',
        packageName: 'app',
      ),
      'lib/src/a.dart',
    );
    expect(projectPathOfUri('package:app/a.dart', from: 'lib/b.dart'), isNull);
    expect(projectPathOfUri('dart:io', from: 'lib/b.dart'), isNull);
  });

  test('libPathOfUri reads the own package\'s path in lib', () {
    expect(libPathOfUri('package:app/src/a.dart', 'app'), 'src/a.dart');
    expect(libPathOfUri('package:other/a.dart', 'app'), isNull);
    expect(libPathOfUri('package:app/a.dart', null), isNull);
  });

  test('libraryFileOf follows a part file to the library it names', () {
    const part = '/app/lib/src/a.part.dart';

    expect(libraryFileOf(part, partOf: '../a.dart'), '/app/lib/a.dart');
    expect(libraryFileOf(part, partOf: 'package:app/a.dart'), part);
    expect(libraryFileOf(part, partOf: null), part);
  });
}
