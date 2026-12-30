import 'dart:io';

import 'package:fide/models/compile_fix_result.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_formatter.dart';
import 'package:fide/services/compile_error_fixer.dart';
import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/git_diffs.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/login_shell_environment.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'git_test_support.dart';
import 'language_server_test_support.dart';
import 'test_files.dart';

/// A plain Dart package, its own only dependency, compiling as it is.
const Map<String, String> _shop = {
  'pubspec.yaml': 'name: shop\nenvironment:\n  sdk: ^3.8.0\n',
  '.dart_tool/package_config.json': '''
{
  "configVersion": 2,
  "packages": [
    {"name": "shop", "rootUri": "../", "packageUri": "lib/", "languageVersion": "3.8"}
  ]
}
''',
  '.gitignore': '.dart_tool/\n',
  'lib/models/product.dart': '''
class Product {
  const Product({required this.name, this.price = 0});

  const Product.free(String label) : name = label, price = 0;

  final String name;
  final double price;
}

class Tea extends Product {
  const Tea() : super(name: 'Tea');
}
''',
  'lib/cart.dart': '''
import 'package:shop/models/product.dart';

class Cart {
  final List<Product> products = [];

  double get total {
    var sum = 0.0;
    for (final product in products) {
      sum += product.price;
    }
    return sum;
  }

  void add(Product product) => products.add(product);
}
''',
  'lib/shop.dart': '''
import 'package:shop/cart.dart';
import 'package:shop/models/product.dart';

String describe(Product product) => product.name;

String tea() => const Tea().name;

Cart sample() => Cart()..add(const Product(name: 'Tea', price: 2));
''',
};

void main() {
  final fixer = CompileErrorFixer.ofDart(
    dart: () async => FlutterSdk.dartExecutable,
    environment: LoginShellEnvironment().load,
    git: GitDiffs(const GitRunner(ProcessRunner())),
    formatter: CodeFormatter(
      const ProcessRunner(),
      () async => FlutterSdk.dartExecutable,
    ),
  );

  /// The shop, committed, then [broken]: text replaced or files written.
  String shopWith(Map<String, String Function(String code)> broken) {
    final root = tempDir('fide_compile_fix_').path;
    writeFiles(root, _shop);
    initGitRepo(root);
    commitAll(root);
    for (final MapEntry(key: path, value: change) in broken.entries) {
      final file = File(p.join(root, path));
      final code = file.existsSync() ? file.readAsStringSync() : '';
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(change(code));
    }
    return root;
  }

  String read(String root, String path) =>
      File(p.join(root, path)).readAsStringSync();

  List<String> leftIn(CompileFixResult result, String root) => [
    for (final error in result.left) error.shownIn(root),
  ];

  test('compiles again after everyday mistakes, each fixed one way', () async {
    final root = shopWith({
      'lib/cart.dart': (code) => code
          .replaceFirst("import 'package:shop/models/product.dart';\n", '')
          .replaceFirst('return sum;', 'return sum')
          .replaceFirst('product.price', 'product.pirce'),
      'lib/files.dart': (_) =>
          'bool isThere(String path) => File(path).existsSync();\n\n'
          'Future<int> size() {\n  final int bytes = await _read();\n'
          '  return bytes.isEvne ? bytes : 0;\n}\n\n'
          'Future<int> _read() async => 1;\n',
    });
    final result = await fixer.fix(root);
    expect(leftIn(result, root), isEmpty);
    expect(result.done, [
      "lib/cart.dart:10: Insert ';'",
      "lib/cart.dart:3: Add import 'package:shop/models/product.dart';",
      "lib/files.dart:1: Add import 'dart:io';",
      "lib/cart.dart:10: Change to 'price'",
      "lib/files.dart:6: Add 'async' modifier",
      "lib/files.dart:7: Change to 'isEven'",
    ]);
    expect(result.changedFiles, [
      p.join(root, 'lib/cart.dart'),
      p.join(root, 'lib/files.dart'),
    ]);
    // As it was before the mistakes, the import where it was
    expect(read(root, 'lib/cart.dart'), _shop['lib/cart.dart']);
    expect(
      read(root, 'lib/files.dart'),
      "import 'dart:io';\n\n"
      'bool isThere(String path) => File(path).existsSync();\n\n'
      'Future<int> size() async {\n  final int bytes = await _read();\n'
      '  return bytes.isEven ? bytes : 0;\n}\n\n'
      'Future<int> _read() async => 1;\n',
    );
  }, timeout: languageServerTestTimeout);

  test('finishes a rename since the last commit, in every file', () async {
    final root = shopWith({
      // The field alone: its constructor, the calls and the uses to follow
      'lib/models/product.dart': (code) =>
          code.replaceFirst('final String name;', 'final String title;'),
      'lib/cart.dart': (code) =>
          code.replaceFirst('class Cart', 'class Basket'),
    });
    final result = await fixer.fix(root);
    expect(leftIn(result, root), isEmpty);
    expect(
      read(root, 'lib/models/product.dart'),
      _shop['lib/models/product.dart']!.replaceAll('name', 'title'),
    );
    expect(
      read(root, 'lib/shop.dart'),
      _shop['lib/shop.dart']!
          .replaceAll('Cart', 'Basket')
          .replaceAll('name', 'title'),
    );
  }, timeout: languageServerTestTimeout);

  test('points imports at a file moved, relative ones kept so', () async {
    final root = shopWith({
      'lib/shop.dart': (code) =>
          code.replaceFirst("'package:shop/cart.dart'", "'cart.dart'"),
    });
    for (final (from, to) in [
      ('lib/models/product.dart', 'lib/data/product.dart'),
      ('lib/cart.dart', 'lib/data/cart.dart'),
    ]) {
      final moved = File(p.join(root, to))..parent.createSync(recursive: true);
      File(p.join(root, from)).renameSync(moved.path);
    }
    final result = await fixer.fix(root);
    expect(leftIn(result, root), isEmpty);
    expect(
      read(root, 'lib/shop.dart'),
      allOf(
        contains("import 'package:shop/data/product.dart';"),
        contains("import 'data/cart.dart';"),
      ),
    );
    expect(
      read(root, 'lib/data/cart.dart'),
      contains("import 'package:shop/data/product.dart';"),
    );
  }, timeout: languageServerTestTimeout);

  test('leaves what has two plausible answers, changing nothing', () async {
    final broken = {
      // A null check or a default; a type or a value; a name nobody wrote
      'lib/answers.dart': (String _) =>
          'int size(String? text) => text.length;\n'
          "int count() => 'one';\n"
          'int total() => p.join(1);\n'
          'Stock stock() => throw UnimplementedError();\n',
      // Two libraries declare Stock, and no other file tells which
      'lib/a.dart': (String _) => 'class Stock {}\n',
      'lib/b.dart': (String _) => 'class Stock {}\n',
    };
    final root = shopWith(broken);
    final result = await fixer.fix(root);
    expect(result.fixedSome, isFalse);
    expect(result.changedFiles, isEmpty);
    expect(leftIn(result, root), hasLength(4));
    expect(read(root, 'lib/answers.dart'), broken['lib/answers.dart']!(''));
  }, timeout: languageServerTestTimeout);

  test('puts every file back when cancelled midway', () async {
    final root = shopWith({
      'lib/cart.dart': (code) => code
          .replaceFirst("import 'package:shop/models/product.dart';\n", '')
          .replaceFirst('return sum;', 'return sum'),
    });
    final broken = read(root, 'lib/cart.dart');
    final cancel = AiCancelToken();
    var rounds = 0;
    await expectLater(
      fixer.fix(
        root,
        cancel: cancel,
        onProgress: (step) {
          // The semicolon is written once the import's round starts
          if (step.startsWith('Fixing') && ++rounds == 2) {
            expect(read(root, 'lib/cart.dart'), contains('return sum;'));
            cancel.cancel();
          }
        },
      ),
      throwsA(isA<AiCancelledException>()),
    );
    expect(read(root, 'lib/cart.dart'), broken);
  }, timeout: languageServerTestTimeout);
}
