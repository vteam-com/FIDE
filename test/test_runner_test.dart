import 'package:fide/models/coverage_state.dart';
import 'package:fide/services/coverage_analyzer.dart';
import 'package:fide/services/coverage_harness.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:fide/services/project_file_walker.dart';
import 'package:fide/services/test_runner.dart';
import 'package:fide/services/test_suite_inspector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'coverage_test_support.dart';
import 'test_files.dart';

void main() {
  final project = useTempDir('fide_test_runner_');
  const cartTest = 'test/cart_test.dart';

  /// Where the output goes, unread.
  final output = BuildOutput(onOutput: (_) {}, onError: (_) {});

  /// The absolute path of the cart.
  String cart() => p.join(project().path, 'lib', 'cart.dart');

  /// A runner of [builds].
  TestRunner runnerOf(FakeCoverageBuilds builds) =>
      TestRunner(builds, const TestSuiteInspector(ProjectFileWalker()));

  setUp(
    () => writeFiles(project().path, {
      'pubspec.yaml': 'name: shop\n',
      'lib/cart.dart': cartCode,
      'lib/web.dart': "import 'dart:js_interop';\n",
    }),
  );

  group('runChanged', () {
    test('measures the changed files again, one no test imports loaded by '
        'the harness', () async {
      writeLcov(project().path, 'lib/cart.dart', {cartGapLine: 1});
      writeFile(cart(), '\n$cartCode');
      expect(CoverageAnalyzer.staleIn(project().path), contains(cart()));
      final builds = FakeCoverageBuilds([
        (0, lcovOf('lib/cart.dart', {cartGapLine + 1: 0})),
      ]);

      final exitCode = await runnerOf(
        builds,
      ).runChanged(project().path, output, tests: const [], changed: [cart()]);

      expect(exitCode, 0);
      expect(builds.ran, [CoverageHarness.changedPathIn(project().path)]);
      final report = const CoverageAnalyzer().analyze(project().path);
      expect(report.fileAt(cart())!.state, CoverageState.measured);
      expect(report.gaps.single.name, 'Cart.total');
    });

    test('runs the tests alone before the coverage was ever '
        'measured', () async {
      final builds = FakeCoverageBuilds([(0, '')]);

      await runnerOf(builds).runChanged(
        project().path,
        output,
        tests: [cartTest],
        changed: [cart()],
      );

      expect(builds.ran, [cartTest]);
      expect(
        const CoverageAnalyzer().analyze(project().path).hasReport,
        isFalse,
      );
    });

    test('a run stopped before its end leaves the report as it is', () async {
      writeLcov(project().path, 'lib/cart.dart', {cartGapLine: 1});
      writeFile(cart(), '\n$cartCode');

      await runnerOf(FakeCoverageBuilds([(-1, '')])).runChanged(
        project().path,
        output,
        tests: [cartTest],
        changed: [cart()],
      );

      expect(CoverageAnalyzer.staleIn(project().path), contains(cart()));
    });
  });

  test('the harness loads the changed libraries the VM can, a part through '
      'its library', () {
    writeFiles(project().path, {
      'lib/shop.dart': "part 'shop.item.dart';\n",
      'lib/shop.item.dart': "part of 'shop.dart';\nclass Item {}\n",
    });
    final item = p.join(project().path, 'lib', 'shop.item.dart');

    final written = const CoverageHarness().writeChanged(project().path, [
      item,
      p.join(project().path, 'lib', 'web.dart'),
      p.join(project().path, 'lib', 'gone.dart'),
    ]);

    expect(written!.files, {item});
  });
}
