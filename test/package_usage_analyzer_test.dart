import 'dart:convert';
import 'dart:io';

import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/services/package_usage_analyzer.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';

/// The stub package's files, by path in its folder.
const Map<String, String> _package = {
  'lib/dots.dart': '''
export 'src/shapes.dart' show Dot, Line, Words;
export 'src/unused.dart';
''',
  'lib/src/shapes.dart': '''
import 'helper.dart';

/// A dot.
class Dot {
  int get size => helper();
}

class Line {}

class Hidden {}

extension Words on String {
  String shout() => toUpperCase();
}
''',
  'lib/src/helper.dart': '''
int helper() => 1;

int other() => 2;
''',
  'lib/src/unused.dart': 'class Unused {}\n',
};

/// Writes [content] at [path], making its folders.
void _write(String path, String content) => File(path)
  ..createSync(recursive: true)
  ..writeAsStringSync(content);

void main() {
  late Directory root;
  late String project;

  setUp(() {
    root = Directory.systemTemp.createTempSync('fide_package_usage_');
    project = p.join(root.path, 'app');
    _write(p.join(project, 'lib', 'main.dart'), '''
import 'package:dots/dots.dart';

final Dot dot = Dot();
final String loud = 'a'.shout();
''');
    _write(p.join(project, 'lib', 'other.dart'), 'class Line {}\n');
    for (final MapEntry(key: path, value: content) in _package.entries) {
      _write(p.join(root.path, 'dots', path), content);
    }
    _write(
      p.join(project, '.dart_tool', 'package_config.json'),
      jsonEncode({
        'configVersion': 2,
        'packages': [
          {'name': 'dots', 'rootUri': '../../dots'},
        ],
      }),
    );
  });

  tearDown(() => root.deleteSync(recursive: true));

  group('PackageUsageAnalyzer', () {
    test('finds the names used, where, and the code they reach', () {
      final usage = const PackageUsageAnalyzer().analyze(project, 'dots')!;

      expect(usage.files, [p.join(project, 'lib', 'main.dart')]);
      expect(usage.exportedNames, 4);
      expect(
        {for (final use in usage.names) use.name: use.places.length},
        {'Dot': 2, 'Words': 1},
      );
      expect(usage.names.first.places.first.line, 3);
      expect(
        [for (final declaration in usage.reached) declaration.name],
        ['helper', 'Dot', 'Words'],
      );
      expect(usage.reachedLines, 1 + 4 + 3);
      expect(usage.totalLines, 2 + 14 + 3 + 1);
    });

    test(
      'tells the agent the names used, where, and the code reached',
      () async {
        final tools = AgentFileTools(
          ProjectFileStore(
            project,
            reader: diskReader,
            searcher: diskSearch,
            walker: diskWalker,
          ),
          CodeEditHooks(
            onStep: (_) {},
            onFileWritten: (_) async {},
            checkBuild: () async => '',
          ),
        );

        expect(
          await tools.packageUsage('dots: ^1.0.0'),
          'dots is imported by 1 file, which use 2 of the 4 names it exports. '
          'Those reach 8 of its 20 lines of Dart.\n'
          'Names used, and where:\n'
          '- Dot: lib/main.dart:3, lib/main.dart:3\n'
          '- Words: lib/main.dart:4\n'
          'Its declarations they reach, with their lines:\n'
          '- helper (lib/src/helper.dart, 1 line)\n'
          '- Dot (lib/src/shapes.dart, 4 lines)\n'
          '- Words (lib/src/shapes.dart, 3 lines)',
        );
        await expectLater(
          tools.packageUsage('missing'),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test('tells nothing of a package pub get did not resolve', () {
      expect(const PackageUsageAnalyzer().analyze(project, 'missing'), isNull);
    });
  });
}
