
import 'package:fide/services/parsed_source_file.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'test_files.dart';

void main() {
  final project = useTempDir('fide_parsed_');

  void write(String relativePath, String content) {
    writeFile(p.join(project().path, relativePath), content);
  }

  test('lists the hand-written Dart files as the project walker does, '
      'leaving out generated code and skipped folders', () {
    write('lib/a.dart', 'class A {}');
    write('lib/src/b.dart', 'class B {}');
    write('lib/a.g.dart', 'class G {}');
    write('lib/.hidden/c.dart', 'class C {}');
    write('lib/build/d.dart', 'class D {}');
    write(
      'lib/e.dart',
      '// GENERATED CODE - DO NOT MODIFY BY HAND\nclass E {}',
    );
    final lib = p.join(project().path, 'lib');
    final expected = [p.join(lib, 'a.dart'), p.join(lib, 'src', 'b.dart')];

    expect(
      ParsedSourceFile.handWritten(project().path, const ['lib']),
      expected,
    );
    expect(
      ParsedSourceFile.readAll(
        lib,
        ignoreName: 'fcheck_test',
      ).map((file) => file.path),
      expected,
    );
  });
}
