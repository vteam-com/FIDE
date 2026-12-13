import 'dart:io';

import 'package:fide/models/source_location.dart';
import 'package:fide/services/code_reference_resolver.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';

void main() {
  late Directory project;
  late CodeReferenceResolver resolver;

  setUp(() {
    project = Directory.systemTemp.createTempSync('fide_references_');
    for (final MapEntry(key: path, value: content) in {
      'lib/cart.dart': 'class Cart {\n  void add() {}\n}\n',
      'lib/a.dart': 'void build() {}\n',
      'lib/b.dart': 'void build() {}\n',
    }.entries) {
      File(p.join(project.path, path))
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    }
    resolver = CodeReferenceResolver(
      ProjectFileStore(
        project.path,
        reader: diskReader,
        searcher: diskSearch,
        walker: diskWalker,
      ),
    );
  });
  tearDown(() => project.deleteSync(recursive: true));

  /// Where [markdown]'s span [text] points, null when nowhere.
  Future<SourceLocation?> placeOf(String markdown, String text) async {
    final references = await resolver.resolve(markdown);
    final linked = references.linked(markdown);
    final href = RegExp('\\[${RegExp.escape(text)}\\]\\(([^)]+)\\)')
        .firstMatch(linked)
        ?.group(1);
    return href == null ? null : references.placeOf(href);
  }

  String file(String path) => p.join(project.path, path);

  test('a file path opens the file, at the line it names', () async {
    expect(
      await placeOf('In `lib/cart.dart`.', 'lib/cart.dart'),
      SourceLocation(file('lib/cart.dart'), 1),
    );
    expect(
      await placeOf('In `lib/cart.dart:2`.', 'lib/cart.dart:2'),
      SourceLocation(file('lib/cart.dart'), 2),
    );
    expect(
      await placeOf('It is in `lib/cart.dart` at line 3.', 'lib/cart.dart'),
      SourceLocation(file('lib/cart.dart'), 3),
    );
    expect(await placeOf('`lib/gone.dart`', 'lib/gone.dart'), isNull);
    expect(await placeOf('`../outside.dart`', '../outside.dart'), isNull);
  });

  test('a name opens its declaration when one file declares it', () async {
    expect(
      await placeOf('`Cart` has `add()`.', 'Cart'),
      SourceLocation(file('lib/cart.dart'), 1),
    );
    expect(
      await placeOf('`Cart` has `add()`.', 'add()'),
      SourceLocation(file('lib/cart.dart'), 2),
    );
    expect(
      await placeOf('`Cart.add`', 'Cart.add'),
      SourceLocation(file('lib/cart.dart'), 2),
    );
    // Declared in two files, so which one is meant is unknown
    expect(await placeOf('`build`', 'build'), isNull);
    expect(await placeOf('`flutter pub get`', 'flutter pub get'), isNull);
  });
}
