import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/coverage_report.dart';
import 'package:fide/models/coverage_test.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/coverage_test_brief.dart';
import 'package:fide/services/coverage_test_prover.dart';
import 'package:fide/services/coverage_test_strength.dart';
import 'package:fide/services/coverage_test_writer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'coverage_test_support.dart';
import 'fake_chat_model.dart';
import 'fake_code_formatter.dart';
import 'fake_dart_analyzer.dart';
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
    report.gaps.first,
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

    expect(builds.ran, ['test/cart${CoverageTestProver.trialSuffix}']);
    expect(Directory(p.join(project().path, 'test')).existsSync(), isFalse);
  });

  group('code only handing values on', () {
    setUp(() {
      report = writeCartProject(
        project().path,
        code: '''
class Cart {
  void open(int at) {
    index = at;
  }
  int? index;
}
''',
      );
    });

    test('is tested by code, the model asked nothing', () async {
      final model = FakeChatModel();

      final test = await write(fakeCoverageTestWriter(model));

      expect(test.linesRun, 1);
      expect(test.content, contains('changed.open(2);'));
      expect(model.chats, isEmpty);
    });

    test('goes to the model when the test of code is not proven', () async {
      final model = FakeChatModel(chatReplies: [answer(cartTestReply)]);

      final test = await write(
        fakeCoverageTestWriter(model, writer: _OnceBrokenWriter()),
      );

      expect(test.linesRun, 1);
      expect(test.content, isNot(contains('changed.open')));
      expect(model.chats, hasLength(1));
    });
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

  group('lints', () {
    /// `dart analyze` finding a lint in the trial file.
    const lint =
        '   info - test/cart${CoverageTestProver.trialSuffix}:7:5 - '
        'Missing type annotation. - always_specify_types';

    test('has dart fix clear what the project lints', () async {
      final analyzer = FakeDartAnalyzer((run) => run == 0 ? lint : '');

      final test = await write(
        fakeCoverageTestWriter(
          FakeChatModel(chatReplies: [answer(cartTestReply)]),
          analyzer: analyzer,
        ),
      );

      expect(test.path, isNotNull);
      expect(analyzer.runs, 2);
    });

    test('drops an import the test does without itself, dart fix left '
        'out', () async {
      final writer = FakeSourceWriter(const FakeCodeFormatter());

      final test = await write(
        fakeCoverageTestWriter(
          FakeChatModel(chatReplies: [answer(cartTestReply)]),
          writer: writer,
          analyzer: FakeDartAnalyzer.printing(
            'warning - test/cart${CoverageTestProver.trialSuffix}:1:8 - '
            'Unused import. - ${DataKeys.unusedImport}',
          ),
        ),
      );

      expect(test.linesRun, 1);
      expect(
        'import '.allMatches(test.content!),
        hasLength(1),
        reason: test.content,
      );
    });

    test('has dart fix clear those its fixes bring too', () async {
      final analyzer = FakeDartAnalyzer(
        (run) => switch (run) {
          0 => lint,
          1 => lint.replaceFirst('always_specify_types', 'directives_ordering'),
          _ => '',
        },
      );

      final test = await write(
        fakeCoverageTestWriter(
          FakeChatModel(chatReplies: [answer(cartTestReply)]),
          analyzer: analyzer,
        ),
      );

      expect(test.path, isNotNull);
      expect(analyzer.runs, 3);
    });

    test('keeps no test with one left, telling the model', () async {
      final model = FakeChatModel(
        chatReplies: [
          for (var i = 0; i < AppMetric.aiCoverageTestAttempts; i++)
            answer(cartTestReply),
        ],
      );

      final test = await write(
        fakeCoverageTestWriter(
          model,
          analyzer: FakeDartAnalyzer.printing(lint),
        ),
      );

      expect(test.contents, isEmpty);
      expect(lastAsked(model), contains('always_specify_types'));
    });
  });

  test('asks for the other gaps of a short file, but needs the one asked '
      'for', () async {
    const otherLine = 6;
    report = writeCartProject(
      project().path,
      code: '''
class Cart {
  int total() {
    return 0;
  }
  int count() {
    return 0;
  }
}
''',
      otherGaps: const {'Cart.count': otherLine},
    );
    final model = FakeChatModel(
      chatReplies: [answer(cartTestReply), answer(cartTestReply)],
    );

    final test = await write(
      fakeCoverageTestWriter(
        model,
        builds: FakeCoverageBuilds([
          (0, 'SF:lib/cart.dart\nDA:$otherLine,1\nend_of_record\n'),
          (0, cartLcov(1)),
        ]),
      ),
    );

    expect('${model.chats.first.last['content']}', contains('`Cart.count`'));
    expect(lastAsked(model), contains('runs none of the lines'));
    expect((test.linesRun, test.linesAsked), (1, 2));
  });

  group('a test missing a change to the code', () {
    /// A run passing on the cart's trial copy too.
    final missed = (
      0,
      cartLcov(
        1,
      ).replaceFirst('cart.dart', 'cart${CoverageTestStrength.librarySuffix}'),
    );

    setUp(
      () => report = writeCartProject(
        project().path,
        code: 'class Cart {\n  int total() {\n    return sum(taxed: false);\n  }\n}\n',
      ),
    );

    test('goes back to the model once, told the change', () async {
      final model = FakeChatModel(
        chatReplies: [answer(cartTestReply), answer(cartTestReply)],
      );

      final test = await write(
        fakeCoverageTestWriter(
          model,
          builds: FakeCoverageBuilds([
            (0, cartLcov(1)),
            missed,
            (0, cartLcov(1)),
            (1, ''),
          ]),
        ),
      );

      expect(
        lastAsked(model),
        contains('`taxed: false` changed to `taxed: true`'),
      );
      expect(test.unnoticed, isEmpty);
      expect(Directory(p.join(project().path, 'lib')).listSync(), hasLength(1));
    });

    test('is kept when no better one comes, saying so', () async {
      final test = await write(
        fakeCoverageTestWriter(
          FakeChatModel(
            chatReplies: [answer(cartTestReply), answer('CANNOT: it is fine')],
          ),
          builds: FakeCoverageBuilds([(0, cartLcov(1)), missed]),
        ),
      );

      expect(test.path, isNotNull);
      expect(test.summary, contains('`taxed: true`'));
    });

    test('is not told of a change its run did not reach', () async {
      final test = await write(
        fakeCoverageTestWriter(
          FakeChatModel(chatReplies: [answer(cartTestReply)]),
        ),
      );

      expect(test.unnoticed, isEmpty);
    });
  });

  test('asks for one short test after a reply cut at its longest', () async {
    final model = FakeChatModel(
      chatReplies: [
        answer(cartTestReply.substring(0, cartTestReply.length - 10)),
        answer(cartTestReply),
      ],
    );

    final test = await write(fakeCoverageTestWriter(model));

    expect(lastAsked(model), contains(AiStrings.aiTestIsCut));
    expect(test.path, isNotNull);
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

  test('sends what an imported file exports, and the tests of the project '
      'using it', () async {
    writeFiles(project().path, {
      'lib/models.dart': "export 'item.dart';\n",
      'lib/item.dart': 'class Item {\n  Item.free();\n  int _cost = 0;\n}\n',
      'test/item_test.dart':
          "void main() {\n  test('free', () => expect(Item.free(), 1));\n"
          "  test('other', () => expect(2, 2));\n}\n",
    });
    report = writeCartProject(
      project().path,
      code: "import 'models.dart';\nint total(Item item) =>\n    item.price;\n",
    );
    final model = FakeChatModel(chatReplies: [answer('CANNOT: enough')]);

    await write(fakeCoverageTestWriter(model));

    expect(lastAsked(model), contains('// models.dart\nclass Item {'));
    expect(lastAsked(model), isNot(contains('_cost')));
    expect(lastAsked(model), contains("test('free'"));
    expect(lastAsked(model), isNot(contains("test('other'")));

    writeFiles(project().path, {
      'test/cart_test.dart':
          "void main() {\n  test('own', () => total(Item.free()));\n}\n",
    });
    final again = FakeChatModel(chatReplies: [answer('CANNOT: enough')]);
    await write(fakeCoverageTestWriter(again));

    expect(lastAsked(again), contains("test('own'"));
    expect(lastAsked(again), isNot(contains("test('free'")));
  });

  test('adds to the test file kept in another folder than the mirror, not '
      'to one of that name testing something else', () async {
    writeFiles(project().path, {
      'test/shop/cart_test.dart':
          "import 'package:shop/cart.dart';\n"
          "void main() {\n  test('own', () {});\n}\n",
      'test/other/cart_test.dart': 'void main() {}\n',
    });

    final test = await write(
      fakeCoverageTestWriter(
        FakeChatModel(chatReplies: [answer(cartTestReply)]),
      ),
    );

    expect(test.path, p.join(project().path, 'test', 'shop', 'cart_test.dart'));
    expect(test.content, contains("test('own'"));
  });

  test('sends the test faking the plugin the lines use, with its helpers, '
      'when the test file does not', () async {
    writeFiles(project().path, {
      'test/cart_test.dart': "void main() {\n  test('own', () {});\n}\n",
      'test/link_test.dart': '''
const links = MethodChannel('plugins.flutter.io/url_launcher');
const unrelated = 1;
void main() {
  void open() {}
  test('a link', () {
    fake(links);
    open();
  });
  test('no link', () => expect(unrelated, 1));
}
''',
    });
    report = writeCartProject(
      project().path,
      code:
          "import 'package:url_launcher/url_launcher.dart';\n"
          'void open() =>\n    launchUrl(site);\n',
    );
    final model = FakeChatModel(chatReplies: [answer('CANNOT: enough')]);

    await write(fakeCoverageTestWriter(model));

    expect(lastAsked(model), contains("test('a link'"));
    expect(lastAsked(model), contains('const links = MethodChannel'));
    expect(lastAsked(model), contains('void open() {}'));
    expect(lastAsked(model), isNot(contains('unrelated')));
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
