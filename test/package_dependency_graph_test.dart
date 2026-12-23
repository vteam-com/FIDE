import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/package_dependency_graph.dart';
import 'package:fide/panels/center/package_dependencies_panel.dart';
import 'package:fide/providers/package_dependency_graph_provider.dart';
import 'package:fide/services/package_dependency_graph_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'test_files.dart';
import 'widget_test_support.dart';

/// How near a glide's spring settles to its end.
const double _glideSettled = 1e-4;

void main() {
  group('PackageDependencyGraphReader', () {
    final dir = useTempDir('fide_package_graph');

    test('draws the project\'s dependencies as fCheck does, counting '
        'them', () {
      writeFile(p.join(dir().path, 'pubspec.yaml'), '''
name: demo
version: 1.2.3
environment:
  sdk: ^3.4.0
dependencies:
  http: ^1.0.0
  path: ^1.9.0
dev_dependencies:
  lints: ^6.0.0
''');

      final graph = PackageDependencyGraphReader.readSync(dir().path);

      expect(graph.direct, 2);
      expect(graph.dev, 1);
      expect(graph.countsText, '2 dependencies, 1 dev');
      expect(graph.size.isEmpty, isFalse);
      expect(String.fromCharCodes(graph.svg), contains('http'));
    });

    test('reads the size from the SVG\'s width and height', () {
      expect(
        PackageDependencyGraphReader.sizeOf(
          '<svg width="120.0" height="340" xmlns="http://www.w3.org/2000/svg"/>',
        ),
        const Size(120, 340),
      );
      expect(
        PackageDependencyGraphReader.sizeOf(
          '<svg xmlns="http://www.w3.org/2000/svg"/>',
        ).isEmpty,
        isTrue,
      );
    });
  });

  test('counts one dependency in the singular', () {
    expect(
      PackageDependencyGraph.countsOf(direct: 1, dev: 0),
      '1 dependency, 0 dev',
    );
  });

  group('PackageDependenciesPanel', () {
    final dir = useTempDir('fide_package_graph_panel');

    testWidgets('shows the graph under its name and counts, fitted to its '
        'width', (tester) async {
      writeFile(p.join(dir().path, 'pubspec.yaml'), '''
name: demo
dependencies:
  http: ^1.0.0
''');
      final graph = PackageDependencyGraphReader.readSync(dir().path);
      await pumpApp(
        tester,
        const PackageDependenciesPanel(),
        overrides: [
          packageDependencyGraphProvider.overrideWith((_) async => graph),
        ],
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining(
          PackageStrings.packageDependencies,
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('1 dependency, 0 dev', findRichText: true),
        findsOneWidget,
      );
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      final width = tester.getSize(find.byType(InteractiveViewer)).width;
      expect(
        viewer.transformationController!.value.getMaxScaleOnAxis(),
        // The glide's spring settles within a hair of its end
        moreOrLessEquals(width / graph.size.width, epsilon: _glideSettled),
      );
    });

    testWidgets('says so when there is nothing to draw', (tester) async {
      await pumpApp(
        tester,
        const PackageDependenciesPanel(),
        overrides: [
          packageDependencyGraphProvider.overrideWith((_) async => null),
        ],
      );
      await tester.pumpAndSettle();

      expect(find.text(PackageStrings.noDependencies), findsOneWidget);
    });
  });
}
