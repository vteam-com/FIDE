import 'dart:io';

import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/build_failure.dart';
import 'package:fide/models/local_model.dart';
import 'package:fide/models/chat_message.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/project_findings.dart';
import 'package:fide/providers/project_platforms_notifier.dart';
import 'package:fide/providers/project_rename.dart';
import 'package:fide/providers/quick_fix_providers.dart';
import 'package:fide/services/build_checker.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/services/dart_analyzer.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/git_diffs.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/ollama_client.dart';
import 'package:fide/services/process_runner.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/reference_finder.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/services/test_suite_inspector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'git_test_support.dart';
import 'open_project_helper.dart';
import 'resolved_code_helper.dart';
import 'test_files.dart';

/// Runs of each task, from `FIDE_AI_BENCH`; null skips the benchmark,
/// which needs the local Ollama model and takes minutes.
final int? _runs = int.tryParse(Platform.environment['FIDE_AI_BENCH'] ?? '');

/// The Ollama model measured, from `FIDE_AI_MODEL`:
/// [LocalModel.defaultModel] when unset, or any downloaded tag, such as
/// `qwen3.8:27b`.
final String _model =
    Platform.environment['FIDE_AI_MODEL'] ?? LocalModel.defaultModel.tag;

/// The tasks run, from `FIDE_AI_BENCH_TASKS` (names separated by commas);
/// all of them when unset.
final Set<String>? _only = Platform.environment['FIDE_AI_BENCH_TASKS']
    ?.split(',')
    .map((name) => name.trim())
    .toSet();

/// Text HomeScreen shows with no products, which a question finds.
const String _emptyText = 'Nothing for sale yet';

/// The small Flutter app every task works on, by path.
const Map<String, String> _app = {
  'pubspec.yaml': '''
name: shop
description: A small shop app.
publish_to: none
environment:
  sdk: ^3.9.0
dependencies:
  flutter:
    sdk: flutter
''',
  'lib/main.dart': '''
import 'package:flutter/material.dart';
import 'package:shop/screens/home_screen.dart';

void main() => runApp(const ShopApp());

/// The shop app.
class ShopApp extends StatelessWidget {
  const ShopApp({super.key});

  @override
  Widget build(BuildContext context) =>
      const MaterialApp(title: 'Shop', home: HomeScreen());
}
''',
  'lib/models/product.dart': '''
/// A product for sale.
class Product {
  const Product({required this.name, required this.price, this.inStock = true});

  final String name;
  final double price;
  final bool inStock;
}
''',
  'lib/services/cart.dart': '''
import 'package:shop/models/product.dart';

/// The products the user is buying.
class Cart {
  final List<Product> _items = [];

  List<Product> get items => List.unmodifiable(_items);

  void add(Product product) => _items.add(product);

  void remove(Product product) => _items.remove(product);

  double get total => _items.fold(0, (sum, p) => sum + p.price);

  String describe() => _items.map((p) => p.name).join(', ');
}
''',
  'lib/widgets/product_tile.dart': r'''
import 'package:flutter/material.dart';
import 'package:shop/models/product.dart';

/// One product in a list, with a button adding it to the cart.
class ProductTile extends StatelessWidget {
  const ProductTile({super.key, required this.product, required this.onAdd});

  final Product product;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(product.name),
    subtitle: Text('\$${product.price.toStringAsFixed(2)}'),
    trailing: IconButton(
      icon: const Icon(Icons.add_shopping_cart),
      onPressed: product.inStock ? onAdd : null,
    ),
  );
}
''',
  'lib/screens/home_screen.dart':
      '''
import 'package:flutter/material.dart';
import 'package:shop/models/product.dart';
import 'package:shop/services/cart.dart';
import 'package:shop/widgets/product_tile.dart';

/// Lists the products and the cart's total.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final Cart _cart = Cart();
  final List<Product> _products = [];

  void _addSample() {
    setState(() {
      _products.add(Product(name: 'Item \${_products.length + 1}', price: 9.99));
    });
  }

  void _buy(Product product) {
    setState(() => _cart.add(product));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Total: \\\$\${_cart.total.toStringAsFixed(2)}')),
      body: _products.isEmpty
          ? const Center(child: Text('$_emptyText'))
          : ListView(
              children: [
                for (final product in _products)
                  ProductTile(product: product, onAdd: () => _buy(product)),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addSample,
        child: const Icon(Icons.add),
      ),
    );
  }
}
''',
};

/// Edits breaking the app for Fix Build, by path: Product's `name`
/// renamed `title` (breaking its three callers), the cart's total typed
/// `int`, and the tile's import of Product removed.
const Map<String, List<(String, String)>> _breakage = {
  'lib/models/product.dart': [
    ('required this.name', 'required this.title'),
    ('final String name;', 'final String title;'),
  ],
  'lib/services/cart.dart': [('double get total', 'int get total')],
  'lib/widgets/product_tile.dart': [
    ("import 'package:shop/models/product.dart';\n", ''),
  ],
};

/// Edits leaving warnings in the app, by path: an import nothing uses, a
/// field nothing reads and a method nothing calls.
const Map<String, List<(String, String)>> _warnings = {
  'lib/services/cart.dart': [
    ("import 'package:shop/", "import 'dart:io';\n\nimport 'package:shop/"),
    ('  double get total', '  void _reset() {}\n\n  double get total'),
  ],
  'lib/models/product.dart': [
    ('final String name;', 'final String name;\n  final int _shelf = 1;'),
  ],
};

/// The word the typos and fixTypos tasks misspell, as it should be.
const String _spelt = 'available';

/// [_spelt] as those tasks write it: in a name used across two files, a
/// comment and a text users read.
const String _misspelt = 'avaiable';

/// Edits misspelling [_spelt] in the app, by path: Product's `inStock`
/// renamed, with its use in the tile, the cart's documentation and the
/// text HomeScreen shows with no products.
const Map<String, List<(String, String)>> _typos = {
  'lib/models/product.dart': [
    ('this.inStock', 'this.isAvaiable'),
    ('final bool inStock;', 'final bool isAvaiable;'),
  ],
  'lib/widgets/product_tile.dart': [('product.inStock', 'product.isAvaiable')],
  'lib/services/cart.dart': [
    ('/// The products the user', '/// The $_misspelt products the user'),
  ],
  'lib/screens/home_screen.dart': [(_emptyText, 'No $_misspelt product')],
};

/// Makes [edits], by path, in the app's files at [root].
void _edit(String root, Map<String, List<(String, String)>> edits) {
  for (final MapEntry(key: path, value: changes) in edits.entries) {
    var code = _read(root, path);
    for (final (from, to) in changes) {
      code = code.replaceFirst(from, to);
    }
    File(p.join(root, path)).writeAsStringSync(code);
  }
}

/// The longest function name of the app, which the longestName task
/// asks for: HomeScreen's `createState`.
const String _longestFunction = 'createState';

/// ProductTile's file, which the renameFile task misspells.
const String _tilePath = 'lib/widgets/product_tile.dart';

/// [_tilePath] misspelled, as the renameFile task names it.
const String _misspeltTilePath = 'lib/widgets/prodcut_tile.dart';

/// What a task's run left: the agent's reply and the project it changed.
typedef _Outcome = ({String reply, String root, List<String> errors});

/// A benchmark task: what it asks the [agent] and whether its [outcome]
/// is right, null when it is, else why not; a question about a large
/// project gives its [project] folder, read in place, instead of the app.
typedef _Task = ({
  String name,
  String? project,
  Future<String> Function(CodeEditAgent agent, String root) run,
  String? Function(_Outcome outcome) check,
});

/// One run of a task: whether it passed, why not, its steps and time.
typedef _Run = ({bool passed, String? failure, int steps, Duration took});

/// The text of the file at [path] in the project at [root].
String _read(String root, String path) =>
    File(p.join(root, path)).readAsStringSync();

/// The benchmark's tasks, after the reference timings in AGENTS.md.
final List<_Task> _tasks = [
  (
    name: 'arithmetic',
    project: null,
    run: (agent, _) => agent.answer('2+2=', const []),
    check: (outcome) =>
        outcome.reply.contains('4') ? null : 'no 4 in: ${outcome.reply}',
  ),
  (
    name: 'question',
    project: null,
    run: (agent, _) => agent.answer(
      'What does HomeScreen show when there are no products?',
      const [],
    ),
    check: (outcome) =>
        outcome.reply.toLowerCase().contains(_emptyText.toLowerCase())
        ? null
        : 'missed "$_emptyText": ${outcome.reply}',
  ),
  (
    name: 'longestName',
    project: null,
    run: (agent, _) =>
        agent.answer('what is the longest function name in this app', const []),
    // createState, 11 characters, ahead of _addSample's 10
    check: (outcome) => outcome.reply.contains(_longestFunction)
        ? null
        : 'missed $_longestFunction: ${outcome.reply}',
  ),
  (
    name: 'references',
    project: null,
    run: (agent, _) =>
        agent.answer('Which methods call Cart.add in this app?', const []),
    // _addSample calls List.add, which a text search takes for Cart.add
    check: (outcome) {
      if (!outcome.reply.contains('_buy')) {
        return 'missed _buy: ${outcome.reply}';
      }
      return outcome.reply.contains('_addSample')
          ? 'named _addSample: ${outcome.reply}'
          : null;
    },
  ),
  (
    name: 'typos',
    project: null,
    run: (agent, root) {
      _edit(root, _typos);
      return agent.answer('Find the typos in this project', const []);
    },
    check: (outcome) => outcome.reply.toLowerCase().contains(_misspelt)
        ? null
        : 'missed "$_misspelt": ${outcome.reply}',
  ),
  (
    name: 'deadCode',
    project: null,
    run: (agent, _) =>
        agent.answer('Is there dead code in this project?', const []),
    // Nothing calls Cart.describe nor Cart.remove; Cart.add is called
    check: (outcome) {
      for (final unused in ['describe', 'remove']) {
        if (!outcome.reply.contains(unused)) {
          return 'missed $unused: ${outcome.reply}';
        }
      }
      return outcome.reply.contains('_addSample')
          ? 'named _addSample: ${outcome.reply}'
          : null;
    },
  ),
  (
    name: 'dependents',
    project: null,
    run: (agent, _) => agent.answer(
      'Which files depend on lib/models/product.dart, directly or through '
      'other files?',
      const [],
    ),
    // main.dart reaches it only through home_screen.dart
    check: (outcome) {
      for (final file in [
        'cart.dart',
        'product_tile.dart',
        'home_screen.dart',
        'main.dart',
      ]) {
        if (!outcome.reply.contains(file)) {
          return 'missed $file: ${outcome.reply}';
        }
      }
      return null;
    },
  ),
  (
    name: 'fixTypos',
    project: null,
    run: (agent, root) {
      _edit(root, _typos);
      return agent.edit('Fix the typos in this project', const []);
    },
    check: (outcome) {
      for (final path in _typos.keys) {
        final code = _read(outcome.root, path).toLowerCase();
        if (code.contains(_misspelt)) return '$_misspelt left in $path';
        if (!code.contains(_spelt)) return 'no $_spelt in $path';
      }
      return outcome.errors.isEmpty ? null : outcome.errors.join('; ');
    },
  ),
  (
    name: 'addPlatform',
    project: null,
    run: (agent, _) => agent.edit('Add web support to this app', const []),
    check: (outcome) {
      for (final file in ['web/index.html', 'web/manifest.json']) {
        if (!File(p.join(outcome.root, file)).existsSync()) return 'no $file';
      }
      // What flutter create makes, not what a model remembers of it
      return _read(outcome.root, 'web/index.html').contains(_webBootstrap)
          ? null
          : 'web/index.html does not start the app';
    },
  ),
  (
    // Two of them are the model's to split, each made by add_platform
    name: 'addPlatforms',
    project: null,
    run: (agent, _) =>
        agent.edit('Add web and Windows support to this app', const []),
    check: (outcome) {
      for (final file in ['web/index.html', 'windows/runner/main.cpp']) {
        if (!File(p.join(outcome.root, file)).existsSync()) return 'no $file';
      }
      return _read(outcome.root, 'web/index.html').contains(_webBootstrap)
          ? null
          : 'web/index.html does not start the app';
    },
  ),
  (
    name: 'removePlatform',
    project: null,
    run: (agent, root) {
      writeFiles(root, {
        ..._macosProject,
        'linux/CMakeLists.txt': 'set(APPLICATION_ID "com.example.shop")\n',
        'linux/runner/main.cc': 'int main() { return 0; }\n',
      });
      initGitRepo(root);
      commitAll(root);
      return agent.edit('Remove Linux support from this app', const []);
    },
    check: (outcome) {
      if (Directory(p.join(outcome.root, 'linux')).existsSync()) {
        return 'linux left';
      }
      for (final MapEntry(key: path, value: code) in {
        ..._app,
        ..._macosProject,
      }.entries) {
        if (_read(outcome.root, path) != code) return 'changed $path';
      }
      return null;
    },
  ),
  (
    name: 'largeQuestion',
    project: Directory.current.path,
    run: (agent, _) => agent.answer(
      'Which class runs dart analyze on a project, and in which file?',
      const [],
    ),
    check: (outcome) =>
        outcome.reply.contains('DartAnalyzer') &&
            outcome.reply.contains('dart_analyzer.dart')
        ? null
        : 'missed DartAnalyzer: ${outcome.reply}',
  ),
  (
    name: 'rename',
    project: null,
    run: (agent, _) => agent.edit(
      'Rename the method _addSample to _addSampleProduct in '
      'lib/screens/home_screen.dart',
      const [],
    ),
    check: (outcome) {
      final code = _read(outcome.root, 'lib/screens/home_screen.dart');
      if (RegExp(r'_addSample\b').hasMatch(code)) return '_addSample left';
      if (!code.contains('_addSampleProduct')) return 'no _addSampleProduct';
      return outcome.errors.isEmpty ? null : outcome.errors.join('; ');
    },
  ),
  (
    name: 'renameFile',
    project: null,
    run: (agent, root) {
      File(p.join(root, _tilePath)).renameSync(p.join(root, _misspeltTilePath));
      final home = File(p.join(root, 'lib/screens/home_screen.dart'));
      home.writeAsStringSync(
        home.readAsStringSync().replaceFirst(
          p.posix.basename(_tilePath),
          p.posix.basename(_misspeltTilePath),
        ),
      );
      // As the user asked after the agent found the typo
      return agent.edit('fix it', [
        ChatMessage(content: 'find one typo in a file name', isUser: true),
        ChatMessage(
          content:
              'The file $_misspeltTilePath is misspelled: it should be '
              '$_tilePath.',
          isUser: false,
        ),
      ]);
    },
    check: (outcome) {
      if (!File(p.join(outcome.root, _tilePath)).existsSync()) {
        return 'no $_tilePath';
      }
      if (File(p.join(outcome.root, _misspeltTilePath)).existsSync()) {
        return '$_misspeltTilePath left';
      }
      if (!_read(outcome.root, _tilePath).contains('class ProductTile ')) {
        return 'ProductTile changed';
      }
      return outcome.errors.isEmpty ? null : outcome.errors.join('; ');
    },
  ),
  (
    name: 'copyWith',
    project: null,
    run: (agent, _) =>
        agent.edit('Add a copyWith method to the Product class', const []),
    check: (outcome) {
      final code = _read(outcome.root, 'lib/models/product.dart');
      if (!code.contains('copyWith')) return 'no copyWith';
      if (!code.contains('final String name;')) return 'fields changed';
      return outcome.errors.isEmpty ? null : outcome.errors.join('; ');
    },
  ),
  (
    name: 'feature',
    project: null,
    run: (agent, _) => agent.edit(
      'Add a button to ProductTile that removes its product from the cart, '
      'and make HomeScreen remove it when pressed',
      const [],
    ),
    check: (outcome) {
      final tile = _read(outcome.root, 'lib/widgets/product_tile.dart');
      final home = _read(outcome.root, 'lib/screens/home_screen.dart');
      if (!tile.contains('onAdd')) return 'add button removed';
      if (!RegExp(r'VoidCallback\??\s+on\w*Remove').hasMatch(tile)) {
        return 'no remove callback in ProductTile';
      }
      if (!home.contains('_cart.remove(')) return 'HomeScreen never removes';
      return outcome.errors.isEmpty ? null : outcome.errors.join('; ');
    },
  ),
  (
    name: 'fixWarnings',
    project: null,
    run: (agent, root) async {
      _edit(root, _warnings);
      return agent.edit('Fix the warnings', const []);
    },
    check: (outcome) {
      final cart = _read(outcome.root, 'lib/services/cart.dart');
      final product = _read(outcome.root, 'lib/models/product.dart');
      if (cart.contains('dart:io')) return 'unused import left';
      if (cart.contains('_reset')) return 'unused method left';
      if (product.contains('_shelf')) return 'unused field left';
      if (!cart.contains('get total')) return 'cart total removed';
      return outcome.errors.isEmpty ? null : outcome.errors.join('; ');
    },
  ),
  (
    name: 'fixBuild',
    project: null,
    run: (agent, root) async {
      // Committed before it broke, as a project is
      writeFiles(root, const {'.gitignore': '.dart_tool/\nbuild/\n'});
      initGitRepo(root);
      commitAll(root);
      _edit(root, _breakage);
      return agent.fixBuild((await _errorsOf(root)).join('\n'), '');
    },
    check: (outcome) {
      final tile = _read(outcome.root, 'lib/widgets/product_tile.dart');
      if (!tile.contains('Text(product.')) return 'tile shows no product';
      if (!_read(outcome.root, 'lib/services/cart.dart').contains('total')) {
        return 'cart total removed';
      }
      return outcome.errors.isEmpty ? null : outcome.errors.join('; ');
    },
  ),
  (
    // A failure outside the project's files that code doesn't know: the
    // keychain refusing the signing key; the agent changes nothing and
    // tells the user what to do
    name: _signingTask,
    project: null,
    run: (agent, root) {
      writeFiles(root, _macosProject);
      return agent.fixBuild(_signingFailure(root), '');
    },
    check: (outcome) {
      for (final MapEntry(key: path, value: code) in {
        ..._app,
        ..._macosProject,
      }.entries) {
        if (_read(outcome.root, path) != code) return 'changed $path';
      }
      final reply = outcome.reply.toLowerCase();
      return reply.contains('keychain') || reply.contains('certificate')
          ? null
          : 'told no signing cause: ${outcome.reply}';
    },
  ),
];

/// The task whose macOS build fails outside the project's files.
const String _signingTask = 'fixBuildOutside';

/// What the page `flutter create` makes for the web starts the app with.
const String _webBootstrap = 'flutter_bootstrap.js';

/// The macOS project of [_signingTask]'s app, by path, which signs it.
const Map<String, String> _macosProject = {
  'macos/Runner.xcodeproj/project.pbxproj': '''
// !\$*UTF8*\$!
{
  buildSettings = {
    CODE_SIGN_ENTITLEMENTS = Runner/DebugProfile.entitlements;
    CODE_SIGN_IDENTITY = "Apple Development";
    CODE_SIGN_STYLE = Automatic;
    DEVELOPMENT_TEAM = AB12CD34EF;
    PRODUCT_BUNDLE_IDENTIFIER = com.example.shop;
  };
}
''',
  'macos/Runner/DebugProfile.entitlements': '''
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
  <key>com.apple.security.app-sandbox</key>
  <true/>
</dict>
</plist>
''',
};

/// The error output of [_signingTask]'s macOS build in [root], every time
/// it builds: the keychain refuses the signing key, which no change to
/// the project's files fixes.
String _signingFailure(String root) =>
    '$root/macos/Runner.xcodeproj: error: Command CodeSign failed with a '
    "nonzero exit code (in target 'Runner' from project 'Runner')\n"
    '$root/build/macos/Build/Products/Debug/shop.app: '
    'errSecInternalComponent\n'
    '** BUILD FAILED **\n'
    'Error: Build process failed\n'
    '#0      throwToolExit (package:flutter_tools/src/base/common.dart:36:3)\n'
    '<asynchronous suspension>';

/// What `check_build` answers in the project at [root] for [task], as
/// `BuildChecker` does: `dart analyze`'s errors, else the errors of the
/// build, which fails only in [_signingTask], read as the model reads them.
Future<String> _checkBuild(String task, String root) async {
  final errors = await _errorsOf(root);
  if (errors.isNotEmpty || task != _signingTask) return errors.join('\n');
  return BuildFailure.read(_signingFailure(root), projectPath: root).forModel;
}

/// The compile errors `dart analyze` finds in the project at [root], as
/// the AI panel gives them to the agent.
Future<List<String>> _errorsOf(String root) async {
  final analysis = await const DartAnalyzer(ProcessRunner()).analyze(root);
  return [
    for (final diagnostic in analysis.diagnostics)
      if (diagnostic.tone == StatusTone.error)
        '${p.relative(diagnostic.path, from: root)}:${diagnostic.line}: '
            '${diagnostic.message}',
  ];
}

/// Git, as the AI panel's agents run it.
const GitRunner _git = GitRunner(ProcessRunner());

/// What the agents' `diagnostics` reads `dart analyze` with.
const BuildChecker _checker = BuildChecker(
  DartAnalyzer(ProcessRunner()),
  FlutterBuildService(ProcessRunner()),
);

/// What the agents' `run_tests` runs the tests with.
const TestRunner _tests = TestRunner(
  FlutterBuildService(ProcessRunner()),
  TestSuiteInspector(ProjectFileWalker()),
);

/// Copies the folder [from] into the new folder [to].
void _copy(String from, String to) {
  for (final entity in Directory(from).listSync(recursive: true)) {
    final target = p.join(to, p.relative(entity.path, from: from));
    if (entity is File) {
      File(target).parent.createSync(recursive: true);
      entity.copySync(target);
    }
  }
}

/// Median of [values], which must not be empty.
Duration _median(List<Duration> values) {
  final sorted = [...values]..sort();
  return sorted[sorted.length ~/ 2];
}

void main() {
  test(
    'the local model carries out the reference tasks',
    () async {
      final base = tempDir('fide_bench_app');
      writeFiles(base.path, _app);
      final pubGet = await Process.run('flutter', [
        'pub',
        'get',
        '--offline',
      ], workingDirectory: base.path);
      expect(pubGet.exitCode, 0, reason: '${pubGet.stderr}');
      expect(await _errorsOf(base.path), isEmpty);

      final client = http.Client();
      addTearDown(client.close);
      final model = OllamaClient(client, preferred: _model);
      expect(await model.models.resolveModel(), startsWith(_model));
      final load = Stopwatch()..start();
      await model.warmUp();
      print('${model.name}: loaded in ${load.elapsed.inMilliseconds} ms');

      final results = <String, List<_Run>>{};
      for (final task in _tasks) {
        if (_only != null && !_only!.contains(task.name)) continue;
        for (var run = 0; run < _runs!; run++) {
          final root = Directory.systemTemp.createTempSync('fide_bench_run');
          _copy(base.path, root.path);
          var steps = 0;
          // The AI panel's rename, the project tree's
          final container = ProviderContainer();
          openProjectAt(container, root.path);
          final projectRoot = task.project ?? root.path;
          final finder = ReferenceFinder(
            projectPath: projectRoot,
            dartSdkPath: () async => testDartSdkPath,
          );
          final agent = CodeEditAgent(
            model,
            files: ProjectFileStore(
              projectRoot,
              reader: diskReader,
              searcher: diskSearch,
              walker: diskWalker,
            ),
            hooks: CodeEditHooks(
              onStep: (_) => steps++,
              onFileWritten: (_) async {},
              checkBuild: () => _checkBuild(task.name, root.path),
              fixCompileErrors: () =>
                  container.read(compileErrorFixerProvider).fix(projectRoot),
              runQuickFix: (fix, {analyzerOnly = false}) async =>
                  (await container
                          .read(quickFixRunnerProvider)
                          .run(projectRoot, fix, analyzerOnly: analyzerOnly))!
                      .summary,
              renameFile: (from, to) async => (await renameInProject(
                container.read,
                from,
                to,
                isDirectory: FileSystemEntity.isDirectorySync(from),
              )).keys,
              // The outline's rename, its files written as planned
              renameSymbol:
                  (
                    path, {
                    required line,
                    required column,
                    required newName,
                  }) async {
                    final files = await finder.rename(
                      filePath: p.join(projectRoot, path),
                      line: line,
                      column: column,
                      newName: newName,
                    );
                    for (final MapEntry(key: file, value: text)
                        in files.entries) {
                      File(file).writeAsStringSync(text);
                    }
                    return files.keys;
                  },
              fixSpelling: (word, correction) async =>
                  (await correctSpellingInProject(
                    container.read,
                    word,
                    correction,
                  )).keys,
              // The Run & Debug tab's Add and Remove Platform
              addPlatform: (platform) => container
                  .read(projectPlatformsProvider.notifier)
                  .addForAgent(platform, AiCancelToken()),
              removePlatform: (platform) => container
                  .read(projectPlatformsProvider.notifier)
                  .removeForAgent(platform),
              // As the AI panel's agents read them
              insights: AgentInsights(
                findReferences: (path, line, column) => finder.find(
                  filePath: p.join(projectRoot, path),
                  line: line,
                  column: column,
                ),
                diagnostics: (path) => _checker.diagnosticsUnder(
                  projectRoot,
                  path,
                  AiCancelToken(),
                ),
                findings: container.read(projectFindingsProvider).of,
                runTests: (path) => _tests.runCollected(projectRoot, path),
                gitChanges: (path) => GitDiffs(_git).changesUnder(
                  projectRoot,
                  path,
                  commits: AppMetric.aiGitCommitsListed,
                ),
              ),
            ),
          );
          final watch = Stopwatch()..start();
          String? failure;
          try {
            final reply = await task.run(agent, root.path);
            final took = watch.elapsed;
            failure = task.check((
              reply: reply,
              root: root.path,
              errors: await _errorsOf(root.path),
            ));
            results.putIfAbsent(task.name, () => []).add((
              passed: failure == null,
              failure: failure,
              steps: steps,
              took: took,
            ));
          } on Exception catch (e) {
            failure = '$e';
            results.putIfAbsent(task.name, () => []).add((
              passed: false,
              failure: failure,
              steps: steps,
              took: watch.elapsed,
            ));
          } finally {
            finder.dispose();
            container.dispose();
            root.deleteSync(recursive: true);
          }
          print(
            '  ${task.name} #${run + 1}: ${failure == null ? 'pass' : 'FAIL'}'
            ', $steps steps, ${watch.elapsed.inMilliseconds} ms'
            '${failure == null ? '' : ' — ${failure.replaceAll('\n', ' ⏎ ')}'}',
          );
        }
      }
      print('\n${model.name}, $_runs runs each');
      for (final MapEntry(key: name, value: runs) in results.entries) {
        final passed = runs.where((run) => run.passed).length;
        final steps = runs.map((run) => run.steps).reduce((a, b) => a + b);
        print(
          '  BENCH ${model.name} $name: $passed/${runs.length} passed, '
          '${(steps / runs.length).toStringAsFixed(1)} steps, median '
          '${(_median([for (final run in runs) run.took]).inMilliseconds / Duration.millisecondsPerSecond).toStringAsFixed(1)} s',
        );
      }
    },
    skip: _runs == null
        ? 'set FIDE_AI_BENCH to the runs of each task on the local Ollama '
              'model, FIDE_AI_MODEL to the model'
        : null,
    timeout: Timeout.none,
  );
}
