import 'dart:io';

import 'package:fide/services/affected_test_runner.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/git_status_reader.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_test_runner.dart';
import 'git_test_support.dart';
import 'package_test_support.dart';
import 'test_files.dart';

void main() {
  final project = useTempDir('fide_affected_');
  const cartTest = 'test/cart_test.dart';
  const userTest = 'test/user_test.dart';

  /// The project's committed files: a cart a screen shows, and a user.
  const files = {
    'pubspec.yaml': 'name: shop\n',
    'lib/cart.dart': "part 'cart.item.dart';\nclass Cart {}\n",
    'lib/cart.item.dart': "part of 'cart.dart';\nclass Item {}\n",
    'lib/screen.dart':
        "import 'package:shop/cart.dart';\nclass Screen { Cart? cart; }\n",
    'lib/user.dart': 'class User {}\n',
    cartTest: "import 'package:shop/screen.dart';\nvoid main() {}\n",
    userTest: "import 'package:shop/user.dart';\nvoid main() {}\n",
    'integration_test/app_test.dart':
        "import 'package:shop/cart.dart';\nvoid main() {}\n",
  };

  /// Writes [content] to [path] under the project.
  void write(String path, String content) =>
      writeFile('${project().path}/$path', content);

  late FakeTestRunner tests;
  late AffectedTestRunner runner;

  setUp(() {
    tests = FakeTestRunner();
    runner = AffectedTestRunner(
      tests,
      GitStatusReader(const GitRunner(ProcessRunner())),
    );
  });

  /// Commits [files] in the project.
  void commit() {
    files.forEach(write);
    initGitRepo(project().path);
    commitAll(project().path);
  }

  test('runs the tests reaching a changed part through other files', () async {
    commit();
    write('lib/cart.item.dart', "part of 'cart.dart';\nclass Line {}\n");

    final lines = <String>[];
    final exitCode = await runner.run(
      project().path,
      BuildOutput(onOutput: lines.add, onError: lines.add),
    );

    expect(exitCode, 0);
    expect(tests.changedRuns, [
      [cartTest],
    ]);
    expect(tests.changed, ['${project().path}/lib/cart.item.dart']);
    expect(lines, [
      'Running 1 test file reaching the 1 file changed:',
      '  $cartTest',
    ]);
  });

  test('follows a deleted file, a staged change and a changed test', () async {
    commit();
    File('${project().path}/lib/cart.dart').deleteSync();
    write(userTest, 'void main() {}\n');
    git(project().path, ['add', userTest]);

    final affected = await runner.find(project().path);

    expect(affected.tests, [cartTest, userTest]);
  });

  test('a test config reaches every test of its folder', () async {
    commit();
    write('test/flutter_test_config.dart', '// wraps the tests\n');

    expect((await runner.find(project().path)).tests, [cartTest, userTest]);
  });

  test('runs every test for a change imports don\'t tell', () async {
    commit();
    write('pubspec.yaml', 'name: shop\nversion: 1.0.0\n');
    write('lib/user.dart', 'class User { int? id; }\n');

    final affected = await runner.find(project().path);
    expect(affected.untraced, 'pubspec.yaml');

    await runner.run(
      project().path,
      BuildOutput(onOutput: (_) {}, onError: (_) {}),
    );
    expect(tests.runs, 1, reason: 'the full run, measuring the coverage');
    expect(tests.selection, isNull);
    expect(tests.changedRuns, isEmpty);
  });

  test('runs nothing without a change a test can see', () async {
    commit();
    expect((await runner.find(project().path)).changed, isEmpty);

    write('README.md', 'Shop\n');
    write('macos/Runner/Info.plist', '<plist/>\n');
    write('lib/unused.dart', 'class Unused {}\n');

    final affected = await runner.find(project().path);
    expect(affected.isEmpty, isTrue);
    expect(affected.reportLines, ['No test reaches the 3 files changed']);
    await runner.run(
      project().path,
      BuildOutput(onOutput: (_) {}, onError: (_) {}),
    );
    expect(tests.runs, 0);
    expect(tests.changedRuns, [isEmpty]);
  });

  test('follows a file committed since its coverage was measured', () async {
    commit();
    const measured = Duration(minutes: 1);
    final report = writeFile(
      '${project().path}/coverage/lcov.info',
      'SF:lib/user.dart\nDA:1,1\nend_of_record\n',
    );
    commitAll(project().path);
    final before = DateTime.now().subtract(measured);
    for (final path in files.keys) {
      File('${project().path}/$path').setLastModifiedSync(before);
    }
    report.setLastModifiedSync(before);
    expect((await runner.find(project().path)).changed, isEmpty);

    File('${project().path}/lib/user.dart').setLastModifiedSync(DateTime.now());

    final affected = await runner.find(project().path);
    expect(affected.changed, ['lib/user.dart']);
    expect(affected.tests, [userTest]);
  });

  test('in a monorepo, a package depended on runs every test, one that '
      'isn\'t none', () async {
    const app = 'app';
    for (final MapEntry(key: path, value: content) in files.entries) {
      write('$app/$path', content);
    }
    write('core/lib/core.dart', 'class Core {}\n');
    write('other/lib/other.dart', 'class Other {}\n');
    final root = '${project().path}/$app';
    writePackageConfig(root, {'shop': root, 'core': '${project().path}/core'});
    write('.gitignore', '.dart_tool/\n');
    initGitRepo(project().path);
    commitAll(project().path);

    write('other/lib/other.dart', 'class Changed {}\n');
    expect((await runner.find(root)).isEmpty, isTrue);

    write('$app/lib/user.dart', 'class User { int? id; }\n');
    expect((await runner.find(root)).tests, [userTest]);

    write('core/lib/core.dart', 'class Changed {}\n');
    expect((await runner.find(root)).untraced, '../core/lib/core.dart');
  });

  test('throws outside a repository', () {
    files.forEach(write);

    expect(runner.find(project().path), throwsA(isA<GitException>()));
  });
}
