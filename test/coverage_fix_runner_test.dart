import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/coverage_gap.dart';
import 'package:fide/models/coverage_gap_kind.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/providers/coverage_fix_runner.dart';
import 'package:fide/providers/planned_edits.dart';
import 'package:fide/providers/quick_fix_providers.dart';
import 'package:fide/services/blocking_task.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/coverage_ignorer.dart';
import 'package:fide/services/coverage_test_writer.dart';
import 'package:fide/services/widget_test_generator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'coverage_test_support.dart';
import 'disk_services.dart';
import 'fake_chat_model.dart';
import 'fake_code_formatter.dart';
import 'fake_source_writer.dart';
import 'notifier_container.dart';
import 'test_files.dart';

/// The line `main` is declared on in the entry point written.
const int _mainLine = 3;

/// What the compile check of a test file it refuses says.
const String _doesNotCompile = 'Undefined name Missing';

/// Generates, for each file, what [generations] holds by its path, and
/// records each file asked for.
class _CannedGenerator extends WidgetTestGenerator {
  _CannedGenerator(this.generations);

  final Map<String, WidgetTestGeneration> generations;

  /// Each file whose tests were generated.
  final List<String> asked = [];

  @override
  Future<WidgetTestGeneration> generateFile({
    required String projectPath,
    required String path,
  }) async {
    asked.add(path);
    return generations[path]!;
  }
}

/// Refuses the test files in [refused] as not compiling, and records the
/// files it tidied.
class _CheckingWriter extends FakeSourceWriter {
  _CheckingWriter(this.refused) : super(const FakeCodeFormatter());

  final Set<String> refused;

  /// The files tidied.
  final List<String> tidied = [];

  @override
  Future<Map<String, String>> checked(
    Map<String, String> contents,
    String action,
  ) async {
    if (contents.keys.any(refused.contains)) throw StateError(_doesNotCompile);
    return super.checked(contents, action);
  }

  @override
  Future<void> tidy(Iterable<String> paths, {Set<String> codes = const {}}) {
    tidied.addAll(paths);
    return super.tidy(paths, codes: codes);
  }
}

void main() {
  final project = useTempDir('fide_coverage_fix_');
  late List<String> reloaded;

  /// The runner writing straight to disk, generating through [generator]
  /// and checking through [writer].
  CoverageFixRunner runner({
    _CannedGenerator? generator,
    _CheckingWriter? writer,
    CoverageTestWriter? tests,
  }) => CoverageFixRunner(
    edits: PlannedEdits((edit) async {
      final planned = await edit();
      for (final MapEntry(key: path, value: content) in planned.entries) {
        writeFile(path, content);
      }
      return planned;
    }),
    ignorer: const CoverageIgnorer(reader: diskReader),
    generator: generator ?? _CannedGenerator(const {}),
    writer: writer ?? _CheckingWriter(const {}),
    tests: tests ?? fakeCoverageTestWriter(FakeChatModel()),
    reloadWritten: (paths) async => reloaded.addAll(paths),
  );

  /// A task the test disposes.
  BlockingTask task() {
    final task = BlockingTask(AppStrings.planning);
    addTearDown(task.dispose);
    return task;
  }

  /// What generating the tests of [widgets] in [testPath] gives, skipping
  /// [skipped].
  WidgetTestGeneration generation(
    String testPath, {
    List<String> widgets = const [],
    List<({String widget, String type})> skipped = const [],
  }) => (
    path: testPath,
    content: "void main() {\n  testWidgets('pumps', (tester) async {});\n}\n",
    added: widgets,
    skipped: skipped,
  );

  setUp(() {
    reloaded = [];
  });

  group('ignore', () {
    late String entry;
    late List<CoverageGap> gaps;

    setUp(() {
      entry = p.join(project().path, 'lib', 'main.dart');
      writeFile(entry, '// The app.\n\nvoid main() {\n  run();\n}\n');
      gaps = [
        CoverageGap(
          location: SourceLocation(entry, _mainLine),
          name: 'main',
          lines: const [_mainLine],
          kind: CoverageGapKind.entryPoint,
        ),
      ];
    });

    test('wraps each entry point in coverage:ignore comments', () async {
      final outcome = await runner().ignore(gaps, task());

      expect(outcome.tone, StatusTone.success);
      expect(
        outcome.message,
        'Left 1 ${AppStrings.entryPointNoun} out of the coverage report',
      );
      expect(
        File(entry).readAsStringSync(),
        '// The app.\n\n${CoverageIgnorer.startComment}\nvoid main() {\n'
        '  run();\n}\n${CoverageIgnorer.endComment}\n',
      );
    });

    test('writes nothing once its task is cancelled', () async {
      final cancelled = task()..cancel();

      final outcome = await runner().ignore(gaps, cancelled);

      expect(outcome.succeeded, isFalse);
      expect(
        File(entry).readAsStringSync(),
        isNot(contains(CoverageIgnorer.startComment)),
      );
    });
  });

  group('writeWidgetTests', () {
    late String card;
    late String broken;
    late String bare;
    late String cardTest;
    late String brokenTest;

    setUp(() {
      String lib(String name) => p.join(project().path, 'lib', name);
      String mirror(String name) => p.join(project().path, 'test', name);
      card = lib('card.dart');
      broken = lib('broken.dart');
      bare = lib('bare.dart');
      cardTest = mirror('card_test.dart');
      brokenTest = mirror('broken_test.dart');
    });

    test('writes the tests that compile, then tidies and reloads them, '
        'telling what it skipped and what failed', () async {
      final generator = _CannedGenerator({
        card: generation(cardTest, widgets: ['Card', 'CardTitle']),
        broken: generation(brokenTest, widgets: ['Broken']),
        bare: generation(
          p.join(project().path, 'test', 'bare_test.dart'),
          skipped: [(widget: 'Bare', type: 'Socket')],
        ),
      });
      final writer = _CheckingWriter({brokenTest});

      final outcome = await runner(
        generator: generator,
        writer: writer,
      ).writeWidgetTests(project().path, {card, broken, bare}, task());

      expect(outcome.tone, StatusTone.success);
      expect(outcome.message, contains('Wrote tests for 2 widgets in 1 file'));
      expect(outcome.message, contains('Skipped Bare (no sample of Socket).'));
      expect(
        outcome.message,
        contains("Didn't compile: ${p.join('lib', 'broken.dart')}:"),
      );
      expect(outcome.message, contains(_doesNotCompile));
      expect(File(cardTest).readAsStringSync(), contains("'pumps'"));
      expect(File(brokenTest).existsSync(), isFalse);
      expect(writer.tidied, [cardTest]);
      expect(reloaded, [cardTest]);
      expect(generator.asked, [card, broken, bare]);
    });

    test('tells what it skipped when it wrote no test', () async {
      final generator = _CannedGenerator({
        bare: generation(
          p.join(project().path, 'test', 'bare_test.dart'),
          skipped: [(widget: 'Bare', type: 'Socket')],
        ),
      });
      final writer = _CheckingWriter(const {});

      final outcome = await runner(
        generator: generator,
        writer: writer,
      ).writeWidgetTests(project().path, {bare}, task());

      expect(outcome.tone, StatusTone.info);
      expect(
        outcome.message,
        '${PlannedEdits.nothingChanged}. Skipped Bare (no sample of Socket).',
      );
      expect(writer.tidied, isEmpty);
      expect(reloaded, isEmpty);
    });

    test('generates nothing once its task is cancelled', () async {
      final generator = _CannedGenerator({
        card: generation(cardTest, widgets: ['Card']),
      });

      final outcome = await runner(generator: generator)
          .writeWidgetTests(project().path, {card}, task()..cancel());

      expect(outcome.succeeded, isFalse);
      expect(generator.asked, isEmpty);
      expect(File(cardTest).existsSync(), isFalse);
      expect(reloaded, isEmpty);
    });
  });

  group('writeTest', () {
    late CoverageReport report;

    setUp(() => report = writeCartProject(project().path));

    test('adds the test proven to run the lines, then tidies and reloads '
        'it', () async {
      final writer = _CheckingWriter(const {});
      final steps = <String>[];

      final outcome =
          await runner(
            writer: writer,
            tests: fakeCoverageTestWriter(
              FakeChatModel(chatReplies: [answer(cartTestReply)]),
            ),
          ).writeTest(
            report,
            report.gaps,
            onStep: steps.add,
            cancel: AiCancelToken(),
          );

      final testPath = p.join(project().path, 'test', 'cart_test.dart');
      expect(outcome.tone, StatusTone.success);
      expect(outcome.message, contains('runs 1 of the 1 lines'));
      expect(File(testPath).readAsStringSync(), contains('Cart().total()'));
      expect(writer.tidied, [testPath]);
      expect(reloaded, [testPath]);
      expect(steps, hasLength(3));
    });

    test('changes nothing when the AI finds no fit test', () async {
      final outcome = await runner(
        tests: fakeCoverageTestWriter(
          FakeChatModel(chatReplies: [answer('CANNOT: no seam')]),
        ),
      ).writeTest(report, report.gaps, onStep: (_) {}, cancel: AiCancelToken());

      expect(outcome.tone, StatusTone.info);
      expect(outcome.message, contains('no seam'));
      expect(reloaded, isEmpty);
      expect(Directory(p.join(project().path, 'test')).existsSync(), isFalse);
    });
  });

  group('coverageFixRunnerProvider', () {
    test('provides no runner while no project is open', () {
      expect(prefsContainer().read(coverageFixRunnerProvider), isNull);
    });

    test("provides a runner once the project's writer is ready", () {
      final container = prefsContainer(
        overrides: [sourceWriterProvider.overrideWithValue(FakeSourceWriter())],
      );

      expect(container.read(coverageFixRunnerProvider), isNotNull);
    });
  });
}
