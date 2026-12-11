import 'dart:io';

import 'package:fide/models/project_search_hits.dart';
import 'package:fide/models/search_options.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';

void main() {
  late Directory lib;

  setUp(() {
    lib = Directory.systemTemp.createTempSync('fide_search_');
    File(p.join(lib.path, 'a.dart')).writeAsStringSync('foo\nfood Foo\n');
    File(p.join(lib.path, 'src', 'b.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync('no match\nfoo\n');
  });

  tearDown(() => lib.deleteSync(recursive: true));

  const service = diskSearch;

  test('searches several folders and merges the hits', () async {
    final tests = Directory.systemTemp.createTempSync('fide_search_tests_');
    addTearDown(() => tests.deleteSync(recursive: true));
    File(p.join(tests.path, 'c_test.dart')).writeAsStringSync('foo here\n');

    final hits = await service.searchFolders(
      [lib.path, tests.path],
      'foo',
      options: const SearchOptions(matchCase: true),
    );

    // Two in a.dart, one in b.dart, one in c_test.dart
    expect(hits.total, 4);
    expect(hits.files, hasLength(3));
  });

  test('finds matches with line numbers and offsets', () async {
    final ProjectSearchHits(:results) = await service.search(
      lib.path,
      'foo',
      options: const SearchOptions(matchCase: true),
    );

    final inA = results
        .where((r) => r.location.path.endsWith('a.dart'))
        .toList();
    expect(
      [for (final r in inA) (r.location.line, r.matchStart)],
      [(1, 0), (2, 0)],
    );
    expect(results, hasLength(3));
  });

  test('skips tool output and hidden folders', () async {
    for (final folder in ['build', '.dart_tool', '.git']) {
      File(p.join(lib.path, folder, 'c.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('foo\n');
    }

    final ProjectSearchHits(:results) = await service.search(
      lib.path,
      'foo',
      options: const SearchOptions(matchCase: true),
    );

    expect(results, hasLength(3));
  });

  test('whole word skips longer words', () async {
    final ProjectSearchHits(:results) = await service.search(
      lib.path,
      'foo',
      options: const SearchOptions(wholeWord: true),
    );

    expect(results.map((r) => r.lineContent), isNot(contains('food')));
    expect(results, hasLength(3));
  });

  test('groups results into a sorted folder tree', () async {
    final ProjectSearchHits(:results) = await service.search(lib.path, 'foo');

    final tree = service.toTree(results, lib.path)!;

    expect([for (final child in tree.children) child.name], ['src', 'a.dart']);
    expect(tree.children.first.children.single.name, 'b.dart');
  });

  test('replaces in the given files, preferring given contents', () async {
    final a = p.join(lib.path, 'a.dart');
    final b = p.join(lib.path, 'src', 'b.dart');

    final replaced = await service.replaceAll(
      [a, b],
      'foo',
      'bar',
      options: const SearchOptions(wholeWord: true),
      contents: {b: 'unsaved foo'},
    );

    expect(replaced.files, {a: 'bar\nfood bar\n', b: 'unsaved bar'});
    expect(replaced.count, 3);
    expect(File(a).readAsStringSync(), 'foo\nfood Foo\n');
  });

  test('lists matches up to the limit, counting the rest', () async {
    const lines = 30;
    const limit = 10;
    File(p.join(lib.path, 'many.dart')).writeAsStringSync('foo\n' * lines);

    final hits = await service.search(
      lib.path,
      'foo',
      options: const SearchOptions(matchCase: true),
      limit: limit,
    );

    // The 3 matches of setUp's files besides the many ones
    const total = lines + 3;
    expect(hits.results, hasLength(limit));
    expect(hits.total, total);
    expect(hits.files, hasLength(3));
  });

  test('no results give no tree', () {
    expect(service.toTree(const [], lib.path), isNull);
  });
}
