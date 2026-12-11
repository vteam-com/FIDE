import 'dart:async';
import 'dart:io';

import 'package:fide/models/project_search_hits.dart';
import 'package:fide/models/search_options.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/analyzer_fix_controller.dart';
import 'package:fide/providers/project_search_controller.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/project_search_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'fake_project_search.dart';

/// The project searched by the fake searches.
const String _project = '/project';

/// One match of [query] in `lib/a.dart`.
ProjectSearchHits _hit(String query) => ProjectSearchHits(
  results: [
    SearchResult(
      location: SourceLocation(p.join(_project, 'lib', 'a.dart'), 1),
      lineContent: query,
      matchStart: 0,
      matchEnd: query.length,
    ),
  ],
  files: [p.join(_project, 'lib', 'a.dart')],
  total: 1,
);

/// A container whose searches go through [search].
ProviderContainer _container(ProjectSearchService search) {
  final container = ProviderContainer(
    overrides: [projectSearchServiceProvider.overrideWithValue(search)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('a search keeps its results, query and unlisted count', () async {
    final container = _container(
      FakeProjectSearch((query) async => _hit(query)),
    );
    final controller = container.read(projectSearchControllerProvider.notifier);

    await controller.search(_project, '  foo ');

    final state = container.read(projectSearchControllerProvider);
    expect(state.query, 'foo');
    expect(state.tree, isNotNull);
    expect(state.matchingFiles, hasLength(1));
    expect(state.unlistedCount, 0);
    expect(state.isSearching, isFalse);
  });

  test('a slow search finishing after a newer one shows nothing', () async {
    final slow = Completer<ProjectSearchHits>();
    final container = _container(
      FakeProjectSearch(
        (query) async => query == 'slow' ? slow.future : _hit(query),
      ),
    );
    final controller = container.read(projectSearchControllerProvider.notifier);

    final first = controller.search(_project, 'slow');
    await controller.search(_project, 'fast');
    slow.complete(_hit('slow'));
    await first;

    expect(container.read(projectSearchControllerProvider).query, 'fast');
  });

  test('a clear drops the results but keeps the options', () async {
    final container = _container(
      FakeProjectSearch((query) async => _hit(query)),
    );
    final controller = container.read(projectSearchControllerProvider.notifier)
      ..setOptions(const SearchOptions(matchCase: true));
    await controller.search(_project, 'foo');

    controller.clear();

    final state = container.read(projectSearchControllerProvider);
    expect(state.tree, isNull);
    expect(state.query, isEmpty);
    expect(state.options.matchCase, isTrue);
  });

  test('a failed search keeps its error', () async {
    final container = _container(
      FakeProjectSearch((_) async => throw const FileSystemException('no')),
    );
    final controller = container.read(projectSearchControllerProvider.notifier);

    await controller.search(_project, 'foo');

    final state = container.read(projectSearchControllerProvider);
    expect(state.error, isA<FileSystemException>());
    expect(state.isSearching, isFalse);
  });

  group('Replace All', () {
    late Directory project;
    late File file;

    setUp(() {
      project = Directory.systemTemp.createTempSync('fide_project_search_');
      file = File(p.join(project.path, 'lib', 'a.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('// foo and foo\n');
    });
    tearDown(() => project.deleteSync(recursive: true));

    test('replaces every match and counts them', () async {
      final container = _container(diskSearch);
      final controller = container.read(
        projectSearchControllerProvider.notifier,
      );
      await controller.search(project.path, 'foo');

      final outcome = await controller.replaceAll(project.path, 'bar');

      expect(outcome.tone, StatusTone.success);
      expect(file.readAsStringSync(), '// bar and bar\n');
    });

    test('cancelled, writes nothing', () async {
      final container = _container(diskSearch);
      final controller = container.read(
        projectSearchControllerProvider.notifier,
      );
      await controller.search(project.path, 'foo');

      final outcome = await controller.replaceAll(
        project.path,
        'bar',
        task: BlockingTask('Replacing')..cancel(),
      );

      expect(outcome.message, AnalyzerFixController.cancelledMessage);
      expect(file.readAsStringSync(), '// foo and foo\n');
    });
  });
}
