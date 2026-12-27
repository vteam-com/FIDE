import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_test.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/coverage_test_brief.dart';
import 'package:fide/services/coverage_test_writer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'coverage_test_support.dart';
import 'fake_chat_model.dart';
import 'fake_code_formatter.dart';
import 'fake_source_writer.dart';
import 'test_files.dart';

/// A writer whose compile check fails, once.
class _OnceBrokenWriter extends FakeSourceWriter {
  _OnceBrokenWriter() : super(const FakeCodeFormatter());

  bool _failed = false;

  @override
  Future<Map<String, String>> checked(
    Map<String, String> contents,
    String action,
  ) {
    if (_failed) return super.checked(contents, action);
    _failed = true;
    throw Exception('Undefined name Basket');
  }
}

void main() {
  final project = useTempDir('fide_coverage_test_');
  late CoverageReport report;

  setUp(() => report = writeCartProject(project().path));

  /// What [writer] makes of the report's gap.
  Future<CoverageTest> write(
    CoverageTestWriter writer, {
    AiCancelToken? cancel,
  }) => writer.write(
    project().path,
    report.gaps.single,
    report.files.single,
    onStep: (_) {},
    cancel: cancel ?? AiCancelToken(),
  );

  /// The last message [model] was sent.
  String lastAsked(FakeChatModel model) =>
      '${model.chats.last.last['content']}';

  test('gives the model the code with the lines not run marked, and no '
      'tool', () async {
    final model = FakeChatModel(chatReplies: [answer(cartTestReply)]);

    final test = await write(fakeCoverageTestWriter(model));

    expect(test.linesRun, 1);
    expect(test.path, p.join(project().path, 'test', 'cart_test.dart'));
    expect(
      lastAsked(model),
      contains('    return 0; ${CoverageTestBrief.notRunMark}'),
    );
    expect(lastAsked(model), contains("'package:shop/cart.dart'"));
    expect(model.toolNames.single, isEmpty);
    expect(model.maxTokens.single, AppMetric.aiCoverageTestMaxTokens);
  });

  test('runs the test from a trial file and leaves nothing written', () async {
    final builds = FakeCoverageBuilds([(0, cartLcov(1))]);

    await write(
      fakeCoverageTestWriter(
        FakeChatModel(chatReplies: [answer(cartTestReply)]),
        builds: builds,
      ),
    );

    expect(builds.ran, ['test/cart${CoverageTestWriter.trialSuffix}']);
    expect(Directory(p.join(project().path, 'test')).existsSync(), isFalse);
  });

  test('tells the model what is wrong until a test runs the lines', () async {
    final model = FakeChatModel(
      chatReplies: [for (var i = 0; i < 3; i++) answer(cartTestReply)],
    );
    final asked = <String>[];

    final test = await write(
      fakeCoverageTestWriter(
        model,
        writer: _OnceBrokenWriter(),
        builds: FakeCoverageBuilds([(0, cartLcov(0)), (0, cartLcov(1))]),
      ),
    );
    for (final chat in model.chats) {
      asked.add('${chat.last['content']}');
    }

    expect(test.path, isNotNull);
    expect(asked[1], contains('Undefined name Basket'));
    expect(asked[2], contains('runs none of the lines'));
  });

  test('keeps no test that fails each time, telling why', () async {
    final test = await write(
      fakeCoverageTestWriter(
        FakeChatModel(
          chatReplies: [
            for (var i = 0; i < AppMetric.aiCoverageTestAttempts; i++)
              answer(cartTestReply),
          ],
        ),
        builds: FakeCoverageBuilds([(1, '')]),
      ),
    );

    expect(test.contents, isEmpty);
    expect(test.reason, contains('Expected: <1>'));
  });

  test('stops at once when the model says no fit test can', () async {
    final test = await write(
      fakeCoverageTestWriter(
        FakeChatModel(chatReplies: [answer('CANNOT: only a full disk does')]),
      ),
    );

    expect(test.reason, TestStrings.noFitTest('only a full disk does'));
  });

  test('asks nothing about lines other systems run', () async {
    const guarded = 6;
    report = writeCartProject(
      project().path,
      code: '''
class Cart {
  int total() {
    if (Platform.isMacOS) {
      return 0;
    }
    return 1;
  }
}
''',
      lines: const [guarded],
    );
    final model = FakeChatModel();

    final test = await write(fakeCoverageTestWriter(model));

    expect(test.isElsewhere, isTrue);
    expect(model.chats, isEmpty);
  });

  test('sends the project types the code uses, without their bodies', () async {
    writeFiles(project().path, {
      'lib/item.dart': '''
class Item {
  /// An item of [price].
  const Item(this.price);
  final int price;
  int taxed() {
    return price * 2;
  }
}
''',
    });
    report = writeCartProject(
      project().path,
      code: "import 'item.dart';\nint total(Item item) =>\n    item.price;\n",
    );
    final model = FakeChatModel(chatReplies: [answer('CANNOT: enough')]);

    await write(fakeCoverageTestWriter(model));

    expect(lastAsked(model), contains('const Item(this.price);'));
    expect(lastAsked(model), contains('int taxed();'));
    expect(lastAsked(model), isNot(contains('price * 2')));
  });

  test('sends the public code reaching private code first and whole, when '
      'the file is long', () async {
    final filler = [
      for (var i = 0; i < 600; i++) 'int filler$i() {\n  return $i;\n}',
    ].join('\n');
    report = writeCartProject(
      project().path,
      code:
          '\nint _total() {\n  return 0;\n}\n$filler\n'
          'int total() {\n  return _total() + 1;\n}\n',
    );
    final model = FakeChatModel(chatReplies: [answer('CANNOT: enough')]);

    await write(fakeCoverageTestWriter(model));

    expect(lastAsked(model), contains('return _total() + 1;'));
    expect(lastAsked(model), contains('never name it, call total,'));
    expect(lastAsked(model), contains('int filler0();'));
    expect(lastAsked(model), isNot(contains('return 599;')));
  });

  test('stops once cancelled, leaving nothing written', () async {
    final cancel = AiCancelToken()..cancel();

    await expectLater(
      write(fakeCoverageTestWriter(FakeChatModel()), cancel: cancel),
      throwsA(isA<AiCancelledException>()),
    );
    expect(Directory(p.join(project().path, 'test')).existsSync(), isFalse);
  });
}
