import 'dart:io';

import 'package:fide/models/code_category.dart';
import 'package:fide/models/project_categories.dart';
import 'package:fide/models/project_node.dart';
import 'package:fide/services/asset_categorizer.dart';
import 'package:fide/services/code_review.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/project_categorizer.dart';
import 'package:fide/services/project_config_reader.dart';
import 'package:fide/services/project_tree_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';

void main() {
  late Directory project;

  setUp(() => project = Directory.systemTemp.createTempSync('fide_categ_'));
  tearDown(() => project.deleteSync(recursive: true));

  void write(String relativePath, String content) {
    File(p.join(project.path, relativePath))
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  Future<ProjectNode> loadedRoot() async {
    final root = ProjectNode(
      name: p.basename(project.path),
      path: project.path,
      type: ProjectNodeType.directory,
    );
    await const ProjectTreeReader().loadTree(root);
    return root;
  }

  /// Groups the project, counting classes from fCheck's analysis of it.
  Future<ProjectCategories> categorize() async =>
      ProjectCategorizer(
        const ProjectTreeReader(),
        const AssetCategorizer(ProjectTreeReader(), ProjectConfigReader()),
        contents: diskReader,
        entries: diskEntries,
      ).categorize(
        await loadedRoot(),
        await const CodeReview().analyze(project.path),
      );

  List<String> names(List<ProjectNode> nodes) => [
    for (final node in nodes) node.name,
  ];

  test('sorts files by folder and by content', () async {
    write('lib/models/user.dart', 'class User {}');
    write('lib/main.dart', 'void main() => runApp(MaterialApp());');
    write('lib/card.dart', 'class Card extends StatelessWidget {}');
    write('lib/util.dart', 'int add(int a, int b) => a + b;');

    final categories = await categorize();

    expect(names(categories.nodes[CodeCategory.models]!), ['user.dart']);
    expect(names(categories.nodes[CodeCategory.views]!), ['main.dart']);
    expect(names(categories.nodes[CodeCategory.widgets]!), ['card.dart']);
    expect(categories.elementCounts[CodeCategory.models], 1);
  });

  test('tells widgets by the classes they extend, across files, and apps '
      'and dialogs by the code, never by a mention', () async {
    write('lib/base.dart', 'abstract class AppCard extends StatelessWidget {}');
    write('lib/banner.dart', 'class Banner extends AppCard {}');
    write('lib/factory.dart', 'class WidgetFactory extends Builder {}');
    write(
      'lib/note.dart',
      '// Not a MaterialApp(, nor a showDialog\nint a = 1;',
    );
    write('lib/router.dart', 'final app = MaterialApp.router();');

    final categories = await categorize();

    expect(names(categories.nodes[CodeCategory.widgets]!), [
      'banner.dart',
      'base.dart',
    ]);
    expect(names(categories.nodes[CodeCategory.views]!), ['router.dart']);
    expect(categories.nodes[CodeCategory.dialogs], isEmpty);
  });

  test('moves showDialog callers to dialogs, but keeps views', () async {
    write('lib/widgets/picker.dart', 'void f() { showDialog(); }');
    write('lib/screens/home.dart', 'void g() { showDialog(); }');

    final categories = await categorize();

    expect(names(categories.nodes[CodeCategory.dialogs]!), ['picker.dart']);
    expect(categories.nodes[CodeCategory.widgets], isEmpty);
    expect(names(categories.nodes[CodeCategory.views]!), ['home.dart']);
  });

  test('counts classes per Dart file, at least one each', () async {
    write('lib/models/chord.dart', 'class Chord {}\n\nclass  FooBar{}');
    write('lib/models/base.dart', 'abstract class Base {}');
    write('lib/models/helpers.dart', 'int add(int a, int b) => a + b;');

    final categories = await categorize();

    expect(categories.sourceFileCounts[CodeCategory.models], 3);
    expect(categories.elementCounts[CodeCategory.models], 4);
  });

  test('counts only public classes toward one class per file', () async {
    write('lib/models/chord.dart', 'class Chord {}\n\nclass _Note {}');
    write('lib/models/scale.dart', 'class _Step {}');

    final categories = await categorize();

    expect(categories.sourceFileCounts[CodeCategory.models], 2);
    expect(categories.elementCounts[CodeCategory.models], 3);
    expect(categories.publicClassCounts[CodeCategory.models], 2);
    expect(categories.multiClassFiles, isEmpty);
  });

  test('lists files declaring more than one public class', () async {
    write('lib/models/chord.dart', 'class Chord {}\nclass Note {}');
    write('lib/models/scale.dart', 'class Scale {}');

    final categories = await categorize();

    expect(categories.multiClassFiles, {
      p.join(project.path, 'lib', 'models', 'chord.dart'): 2,
    });
  });

  test('rolls multi-class files up to their folders', () async {
    write('lib/models/music/chord.dart', 'class Chord {}\nclass Note {}');
    write('lib/models/music/key.dart', 'class Key {}\nclass Mode {}');
    write('lib/models/scale.dart', 'class Scale {}\nclass Step {}');

    final categories = await categorize();

    expect(categories.multiClassFolders, {
      p.join(project.path, 'lib'): 3,
      p.join(project.path, 'lib', 'models'): 3,
      p.join(project.path, 'lib', 'models', 'music'): 2,
    });
  });

  test('a one-class-per-file ignore counts its file as one', () async {
    write(
      'lib/models/chord.dart',
      '// ignore: fcheck_one_class_per_file\nclass Chord {}\nclass Note {}',
    );

    final categories = await categorize();

    expect(categories.elementCounts[CodeCategory.models], 2);
    expect(categories.publicClassCounts[CodeCategory.models], 1);
    expect(categories.multiClassFiles, isEmpty);
  });

  test('follows fCheck: a widget and its private State share a file', () async {
    write(
      'lib/widgets/counter.dart',
      'class Counter extends StatefulWidget {}\n'
          'class _CounterState extends State<Counter> {}',
    );

    final categories = await categorize();

    expect(categories.publicClassCounts[CodeCategory.widgets], 1);
    expect(categories.multiClassFiles, isEmpty);
  });

  test('counts each Dart file once until fCheck has analyzed it', () async {
    write('lib/models/chord.dart', 'class Chord {}\nclass Note {}');

    final categories = await ProjectCategorizer(
      const ProjectTreeReader(),
      const AssetCategorizer(ProjectTreeReader(), ProjectConfigReader()),
      contents: diskReader,
      entries: diskEntries,
    ).categorize(await loadedRoot());

    expect(categories.elementCounts[CodeCategory.models], 1);
    expect(categories.publicClassCounts[CodeCategory.models], 1);
    expect(categories.multiClassFiles, isEmpty);
  });

  test('counts translations in ARB files', () async {
    write('lib/l10n/app_en.arb', '{"@@locale": "en", "a": "A", "b": "B"}');

    final categories = await categorize();

    expect(categories.elementCounts[CodeCategory.localization], 2);
  });

  test('reads each file once per run, and again only once changed', () async {
    write('lib/main.dart', 'void main() => runApp(MaterialApp());');
    write('lib/card.dart', 'class Card extends StatelessWidget {}');
    write('lib/widgets/ask.dart', 'void ask() => showDialog();');
    write('lib/l10n/app_en.arb', '{"@@locale": "en", "a": "A"}');
    final reads = <String>[];
    final categorizer = ProjectCategorizer(
      const ProjectTreeReader(),
      const AssetCategorizer(ProjectTreeReader(), ProjectConfigReader()),
      contents: _CountingReader(
        (path) => reads.add(p.relative(path, from: project.path)),
      ),
      entries: diskEntries,
    );

    final first = await categorizer.categorize(await loadedRoot());
    expect(reads, hasLength(reads.toSet().length));
    expect(
      reads,
      containsAll([
        'lib/main.dart',
        'lib/card.dart',
        'lib/widgets/ask.dart',
        'lib/l10n/app_en.arb',
      ]),
    );
    expect(names(first.nodes[CodeCategory.dialogs]!), ['ask.dart']);

    reads.clear();
    await categorizer.categorize(await loadedRoot());
    expect(reads, isEmpty);

    write('lib/card.dart', 'class Card extends StatelessWidget { int a; }');
    final again = await categorizer.categorize(await loadedRoot());
    expect(reads, ['lib/card.dart']);
    expect(names(again.nodes[CodeCategory.widgets]!), ['card.dart']);
  });
}

/// Reads files from disk, telling [onRead] about each.
class _CountingReader extends FileContentReader {
  _CountingReader(this.onRead);

  final void Function(String path) onRead;

  @override
  Future<String> read(String filePath) {
    onRead(filePath);
    return super.read(filePath);
  }
}
