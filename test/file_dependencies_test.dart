import 'package:fide/models/file_dependencies.dart';
import 'package:fide/services/agent_reports.dart';
import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/services/import_graph_reader.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'disk_services.dart';
import 'fake_chat_model.dart';
import 'test_files.dart';

void main() {
  final project = useTempDir('fide_file_dependencies');

  setUp(
    () => writeFiles(project().path, {
      'pubspec.yaml': 'name: shop\n',
      'lib/product.dart': 'class Product {}\n',
      'lib/cart.dart': "import 'package:shop/product.dart';\nclass Cart {}\n",
      // Generated code carries a dependency too
      'lib/home.g.dart': "// GENERATED CODE\nexport 'cart.dart';\n",
      'lib/main.dart': "import 'home.g.dart';\nvoid main() {}\n",
      'lib/other.dart': 'class Other {}\n',
      'test/cart_test.dart':
          "import 'package:shop/cart.dart';\nvoid main() {}\n",
    }),
  );

  test('tells the direct dependents from those through others', () {
    final found = FileDependencies.of(
      ImportGraphReader.readSync(project().path),
      'lib/product.dart',
    )!;

    expect(
      AgentReports.fileDependencies(found),
      'lib/product.dart\n'
      'Imports (0): none\n'
      'Imported by (1): lib/cart.dart\n'
      'Depending on it through those (2): lib/home.g.dart, lib/main.dart\n'
      'Tests reaching it (1): test/cart_test.dart',
    );
  });

  test('the agent reads them, refusing what is no Dart file', () async {
    final agent = CodeEditAgent(
      FakeChatModel(),
      files: ProjectFileStore(
        project().path,
        reader: diskReader,
        searcher: diskSearch,
        walker: diskWalker,
      ),
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async => '',
      ),
    );

    expect(
      await agent.tools.project.fileDependencies('lib/cart.dart'),
      contains('Imports (1): lib/product.dart'),
    );
    await expectLater(
      agent.tools.project.fileDependencies('lib/missing.dart'),
      throwsFormatException,
    );
    await expectLater(
      agent.tools.project.fileDependencies('../outside.dart'),
      throwsFormatException,
    );
  });
}
