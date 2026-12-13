import 'dart:io';

import 'package:fide/models/project_search_hits.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'fake_project_search.dart';

void main() {
  late Directory project;
  late ProjectFileStore store;

  setUp(() {
    project = Directory.systemTemp.createTempSync('fide_store_');
    File(p.join(project.path, 'lib', 'main.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync('void main() {}');
    File(p.join(project.path, 'build', 'out.txt'))
      ..createSync(recursive: true)
      ..writeAsStringSync('');
    store = ProjectFileStore(
      project.path,
      reader: diskReader,
      searcher: diskSearch,
      walker: diskWalker,
    );
  });
  tearDown(() => project.deleteSync(recursive: true));

  test('lists project files without build output, up to a limit', () async {
    await store.write('lib/b.dart', '');

    expect(await store.list('.', limit: 10), [
      p.join('lib', 'b.dart'),
      p.join('lib', 'main.dart'),
    ]);
    expect(await store.list('lib', limit: 1), hasLength(1));
  });

  test('lists the source folders first', () async {
    await store.write('docs/a.md', '');
    await store.write('macos/b.swift', '');

    expect(await store.list('.', limit: 1), [p.join('lib', 'main.dart')]);
    expect((await store.list('.', limit: 10)).last, p.join('macos', 'b.swift'));
  });

  test('reads and writes files inside the project, creating folders', () async {
    expect(await store.read('lib/main.dart'), 'void main() {}');

    await store.write('lib/src/a.dart', 'class A {}');

    expect(
      File(p.join(project.path, 'lib', 'src', 'a.dart')).readAsStringSync(),
      'class A {}',
    );
    expect(
      store.resolve('lib/main.dart'),
      p.join(project.path, 'lib', 'main.dart'),
    );
    expect(store.resolve('.'), p.normalize(project.path));
  });

  test('searches hand-written Dart first, each line once, cut short', () async {
    await store.write('coverage/report.html', 'language');
    await store.write('lib/l10n/app_localizations.dart', 'language');
    await store.write('lib/l10n/app_en.arb', '"language": "Language"');
    await store.write('lib/menu.dart', "const language = 'language';");
    await store.write('web/min.js', 'language${'x' * 1000}');

    final found = await store.search('language', limit: 10);

    expect(
      found.first,
      "${p.join('lib', 'menu.dart')}:1: "
      "const language = 'language';",
    );
    expect(found.where((line) => line.contains('menu.dart')), hasLength(1));
    expect(
      found.indexWhere((line) => line.startsWith('coverage')),
      greaterThan(found.indexWhere((line) => line.contains('app_en.arb'))),
    );
    expect(found.every((line) => line.length < 300), isTrue);
    expect(await store.search('language', limit: 1), hasLength(1));
  });

  test('a search leads with the files named after it', () async {
    for (final name in ['a_strings', 'b_metrics', 'c_tools']) {
      await store.write('lib/$name.dart', '// runs dart analyze\n' * 3);
    }
    await store.write(
      'lib/services/dart_analyzer.dart',
      '/// Runs `dart analyze` on a project.',
    );

    final found = await store.search('dart analyze', limit: 3);

    expect(found, hasLength(3));
    expect(found.first, startsWith(p.join('lib', 'services', 'dart_analyzer')));
  });

  test('lists a folder holding no source folder alone', () async {
    await store.write('macos/a.swift', '');
    await store.write('macos/b.swift', '');

    expect(await store.list('macos', limit: 1), hasLength(1));
    expect(await store.list('lib', limit: 10), [p.join('lib', 'main.dart')]);
  });

  test('ranks a Dart file gone since the search as hand-written', () async {
    final gone = p.join(project.path, 'lib', 'gone.dart');
    final searching = ProjectFileStore(
      project.path,
      searcher: FakeProjectSearch(
        (query) async => ProjectSearchHits(
          results: [
            SearchResult(
              location: SourceLocation(gone, 1),
              lineContent: query,
              matchStart: 0,
              matchEnd: query.length,
            ),
          ],
          files: [gone],
          total: 1,
        ),
      ),
      reader: diskReader,
      walker: diskWalker,
    );

    expect(await searching.search('language', limit: 10), [
      '${p.join('lib', 'gone.dart')}:1: language',
    ]);
  });

  test('lists the hand-written Dart files holding a whole name', () async {
    await store.write('lib/analyzer.dart', 'class DartAnalyzer {}');
    await store.write('lib/other.dart', 'class DartAnalyzerTest {}');
    await store.write('lib/main.g.dart', 'class DartAnalyzer {}');
    await store.write('lib/notes.md', 'DartAnalyzer');

    expect(await store.dartFilesNaming('DartAnalyzer'), [
      p.join('lib', 'analyzer.dart'),
    ]);
  });

  test('lists the hand-written Dart files under a folder', () async {
    await store.write('lib/src/a.dart', '');
    await store.write('lib/a.g.dart', '');
    await store.write('lib/notes.md', '');

    expect(await store.dartFilesUnder('lib'), [
      p.join('lib', 'main.dart'),
      p.join('lib', 'src', 'a.dart'),
    ]);
    expect(store.dartFilesUnder('..'), throwsFormatException);
  });

  test('refuses paths outside the project', () {
    expect(() => store.resolve('../escape.dart'), throwsFormatException);
    expect(store.read('../escape.dart'), throwsFormatException);
    expect(store.write('../escape.dart', ''), throwsFormatException);
    expect(store.list('..', limit: 1), throwsFormatException);
  });
}
