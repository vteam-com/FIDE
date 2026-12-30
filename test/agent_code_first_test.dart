import 'package:fide/models/compile_error.dart';
import 'package:fide/models/compile_fix_result.dart';
import 'package:fide/models/dart_analysis.dart_diagnostic.dart';
import 'package:fide/models/git_changes.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/status_tone.dart';
import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'fake_chat_model.dart';
import 'test_files.dart';

/// What FIDE's code does of a build or a request before the model reads it.
void main() {
  const missingImport = "lib/cart.dart:1: Undefined class 'Product'.";
  const wrongType =
      "lib/cart.dart:2: A value of type 'double' can't be "
      "returned.";
  const imported = "lib/cart.dart:1: Add import 'product.dart';";

  late String root;

  /// How many times the code fix ran.
  late int fixRuns;

  /// The quick fixes run, each on what `dart analyze` reports alone or not.
  late List<(QuickFix, bool)> quickFixes;

  setUp(() {
    root = tempDir('fide_code_first_').path;
    writeFiles(root, {
      'lib/cart.dart': 'Product? product;\nint total() => 1.5;\n',
    });
    fixRuns = 0;
    quickFixes = [];
  });

  CompileError errorOf(String told) {
    final [path, line, message] = told.split(RegExp(r':\s*'));
    return CompileError(
      location: SourceLocation(p.join(root, path), int.parse(line)),
      offset: 0,
      subject: '',
      code: '',
      message: message,
    );
  }

  /// The item of [items] at [index], the last past them.
  T nth<T>(List<T> items, int index) =>
      index < items.length ? items[index] : items.last;

  /// An agent whose builds fail with each of [builds] in turn, the last
  /// again and again, and whose code leaves [left] of them; the problems
  /// `dart analyze` finds are each of [problems] in turn.
  CodeEditAgent agentOf(
    FakeChatModel model, {
    required List<String> builds,
    CompileFixResult Function()? fix,
    List<List<DartDiagnostic>> problems = const [[]],
    String diff = '',
  }) {
    var built = 0;
    var analyzed = 0;
    return CodeEditAgent(
      model,
      files: ProjectFileStore(
        root,
        reader: diskReader,
        searcher: diskSearch,
        walker: diskWalker,
      ),
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async => nth(builds, built++),
        fixCompileErrors: fix == null
            ? null
            : () async {
                fixRuns++;
                return fix();
              },
        runQuickFix: (fix, {analyzerOnly = false}) async {
          quickFixes.add((fix, analyzerOnly));
          return '${fix.label}: fixed 1 file';
        },
        insights: AgentInsights(
          findReferences: (_, _, _) async => const [],
          diagnostics: (_) async => nth(problems, analyzed++),
          findings: (_) async => const [],
          gitChanges: (_) async => GitChanges(log: '', status: '', diff: diff),
          runTests: (_) async => throw UnimplementedError(),
        ),
      ),
    );
  }

  CompileFixResult fixing(List<String> done, {List<String> left = const []}) =>
      CompileFixResult(
        done: done,
        changedFiles: [p.join(root, 'lib/cart.dart')],
        left: [for (final error in left) errorOf(error)],
      );

  group('Fix Build', () {
    test('is answered by code when it fixes every error', () async {
      final model = FakeChatModel();
      final agent = agentOf(model, builds: [''], fix: () => fixing([imported]));

      final reply = await agent.fixBuild(missingImport, '');

      expect(reply, contains('- $imported'));
      expect(model.chats, isEmpty);
    });

    test('leaves the model what needs judgment, with its cause', () async {
      final model = FakeChatModel(chatReplies: [answer('Fixed the type.')]);
      final agent = agentOf(
        model,
        builds: [wrongType],
        fix: () => fixing([imported], left: [wrongType]),
        diff: '-double total()\n+int total()',
      );

      expect(
        await agent.fixBuild('$missingImport\n$wrongType', ''),
        'Fixed the type.',
      );

      final asked = model.chats.single.last['content'] as String;
      expect(
        asked,
        startsWith('Build errors:\n$wrongType\n    2 | int total() => 1.5;'),
      );
      expect(asked, isNot(contains(missingImport)));
      expect(asked, contains('- $imported'));
      expect(asked, contains('```diff\n-double total()\n+int total()\n```'));
    });

    test("leaves errors out of Dart's code to the model", () async {
      final model = FakeChatModel(chatReplies: [answer('Sign in again.')]);
      final agent = agentOf(
        model,
        builds: ['no'],
        fix: () => fixing([imported]),
      );

      await agent.fixBuild('macos/Runner.xcodeproj: error: CodeSign', '');

      expect(fixRuns, 0);
      expect(model.chats, hasLength(1));
    });

    test("goes on with the user's notes asking for more", () async {
      final model = FakeChatModel(chatReplies: [answer('Renamed the tile.')]);
      final agent = agentOf(model, builds: [''], fix: () => fixing([imported]));

      final reply = await agent.fixBuild(missingImport, 'also add a tile');

      expect(reply, contains(imported));
      expect(reply, contains('Renamed the tile.'));
    });

    test('is left to the model when code can not look', () async {
      final model = FakeChatModel(chatReplies: [answer('Imported it.')]);
      final agent = agentOf(
        model,
        builds: [''],
        fix: () => throw StateError('no analysis'),
      );

      expect(await agent.fixBuild(missingImport, ''), 'Imported it.');
    });
  });

  group('check_build', () {
    test("repairs the model's own slips, telling what is left", () async {
      final model = FakeChatModel(
        chatReplies: [
          toolCall('read_file', {'path': 'lib/cart.dart'}),
          toolCall('check_build', {'changes': 'x'}),
          // The same call as before the repair: read again, not a repeat
          toolCall('read_file', {'path': 'lib/cart.dart'}),
          answer('Done.'),
        ],
      );
      final agent = agentOf(
        model,
        builds: ['$missingImport\n$wrongType'],
        fix: () => fixing([imported], left: [wrongType]),
      );

      // A file changed, though the model wrote none
      expect(await agent.edit('add a product', const []), 'Done.');

      final results = [
        for (final message in model.chats.last)
          if (message['role'] == 'tool') message['content'] as String,
      ];
      expect(results[1], contains('- $imported'));
      expect(results[1], endsWith('$wrongType\n    2 | int total() => 1.5;'));
      expect(results.last, isNot(contains('Same result')));
    });

    test('looks for fixes once while the errors stay the same', () async {
      final model = FakeChatModel(
        chatReplies: [
          for (var step = 0; step < 2; step++) ...[
            toolCall('check_build', {'changes': 'x'}),
            toolCall('write_file', {
              'path': 'lib/a$step.dart',
              'content': 'int a = 1;',
            }),
          ],
          answer('Done.'),
        ],
      );
      final agent = agentOf(
        model,
        builds: [wrongType],
        fix: () => CompileFixResult.none([errorOf(wrongType)]),
      );

      await agent.edit('add a product', const []);

      expect(fixRuns, 1);
    });
  });

  group('A plain request to fix the problems', () {
    DartDiagnostic problem(String code, StatusTone tone) => DartDiagnostic(
      path: p.join(root, 'lib/cart.dart'),
      line: 2,
      tone: tone,
      message: 'About $code.',
      code: code,
    );

    test('is done by the quick fixes, with no model', () async {
      final model = FakeChatModel();
      final agent = agentOf(
        model,
        builds: [''],
        problems: [
          for (var asked = 0; asked < 2; asked++)
            [
              problem('unused_import', StatusTone.warning),
              problem('unused_element', StatusTone.warning),
              // Not asked for
              problem('avoid_print', StatusTone.info),
            ],
          [problem('avoid_print', StatusTone.info)],
        ],
      );

      final reply = await agent.edit('Fix all the warnings', const []);

      expect(reply, contains('- Remove Unused Imports: fixed 1 file'));
      expect(quickFixes, [
        // Never the dead code fCheck alone finds, which nobody asked about
        (QuickFix.removeDeadCode, true),
        (QuickFix.removeUnusedImports, true),
      ]);
      expect(model.chats, isEmpty);
    });

    test('leaves the model the problems code can not fix', () async {
      final model = FakeChatModel(chatReplies: [answer('Fixed the type.')]);
      final agent = agentOf(
        model,
        builds: [wrongType],
        fix: () => fixing([imported], left: [wrongType]),
        problems: [
          [
            problem('undefined_class', StatusTone.error),
            problem('return_of_invalid_type', StatusTone.error),
          ],
          [problem('return_of_invalid_type', StatusTone.error)],
        ],
      );

      final reply = await agent.edit('fix the errors in this app', const []);

      // Code changed a file, so the reply claims nothing false
      expect(reply, 'Fixed the type.');
      final asked = model.chats.single.last['content'] as String;
      expect(asked, startsWith('fix the errors in this app'));
      expect(asked, contains(imported));
      expect(asked, contains('return_of_invalid_type'));
      expect(asked, isNot(contains('undefined_class')));
    });

    test('says when there is none', () async {
      final model = FakeChatModel();
      final agent = agentOf(
        model,
        builds: [''],
        problems: [
          [problem('avoid_print', StatusTone.info)],
        ],
      );

      final reply = await agent.edit('Fix the errors', const []);

      expect(reply, contains('nothing to fix'));
      expect(quickFixes, isEmpty);
      expect(model.chats, isEmpty);
    });
  });
}
