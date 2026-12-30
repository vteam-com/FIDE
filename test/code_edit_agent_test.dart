import 'dart:io';
import 'dart:isolate';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/core_constants.dart';
import 'package:fide/models/chat_message.dart';
import 'package:fide/models/finding_kind.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/models/git_changes.dart';
import 'package:fide/models/output_log.dart';
import 'package:fide/models/quality_issue.dart';
import 'package:fide/models/quality_issue.quality_finding.dart';
import 'package:fide/models/quick_fix.dart';
import 'package:fide/models/search_result.dart';
import 'package:fide/models/source_location.dart';
import 'package:fide/models/test_run_outcome.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'fake_chat_model.dart';

/// A project held in memory, keyed by project-relative path, keeping the
/// real store's path guard.
class _MemoryFileStore extends ProjectFileStore {
  _MemoryFileStore(this.files)
    : super(
        rootPath,
        reader: diskReader,
        searcher: diskSearch,
        walker: diskWalker,
      );

  /// Root every path resolves under.
  static const String rootPath = '/project';

  /// The files' content by relative path.
  final Map<String, String> files;

  @override
  Future<List<String>> list(String folder, {required int limit}) async {
    resolve(folder);
    return files.keys.toList()..sort();
  }

  @override
  Future<String> read(String path) async =>
      files[_relative(path)] ??
      (throw FileSystemException('No such file', path));

  @override
  Future<String> readToEdit(String path) => read(path);

  @override
  Future<List<String>> search(String text, {required int limit}) async => [
    for (final MapEntry(key: path, value: content) in files.entries)
      for (final (index, line) in content.split('\n').indexed)
        if (line.contains(text)) '$path:${index + 1}: $line',
  ];

  @override
  Future<List<String>> dartFilesNaming(String name) async => [
    for (final MapEntry(key: path, value: content) in files.entries)
      if (path.endsWith('.dart') && content.contains(name)) path,
  ]..sort();

  @override
  Future<List<String>> dartFilesUnder(String folder) async => [
    for (final path in files.keys)
      if (path.endsWith('.dart') && p.isWithin(folder, path)) path,
  ]..sort();

  @override
  Future<void> write(String path, String content) async {
    files[_relative(path)] = content;
  }

  String _relative(String path) => p.relative(resolve(path), from: rootPath);
}

void main() {
  late _MemoryFileStore store;
  late List<String> written;

  setUp(() {
    store = _MemoryFileStore({'lib/main.dart': 'void main() { print(1) }'});
    written = [];
  });

  /// An agent whose [model] answers, stopped by [cancelToken], whose build
  /// passes.
  CodeEditAgent agentOf(FakeChatModel model, {AiCancelToken? cancelToken}) =>
      CodeEditAgent(
        model,
        files: store,
        cancelToken: cancelToken,
        hooks: CodeEditHooks(
          onStep: (_) {},
          onFileWritten: (path) async => written.add(path),
          checkBuild: () async => '',
        ),
      );

  /// The tool results the agent sent in its last chat request to [model].
  List<Map<String, dynamic>> toolResults(FakeChatModel model) => [
    for (final message in model.chats.last)
      if (message['role'] == 'tool') message,
  ];

  test('edits files through skills and checks the build', () async {
    final model = FakeChatModel(
      chatReplies: [
        toolCall('replace_in_file', {
          'path': 'lib/main.dart',
          'old_text': 'print(1)',
          'new_text': 'print(1);',
        }),
        toolCall('check_build', {}),
        answer('Added the missing semicolon.'),
      ],
    );

    final summary = await agentOf(model).fixBuild("Expected ';'", '');

    expect(summary, 'Added the missing semicolon.');
    expect(store.files['lib/main.dart'], 'void main() { print(1); }');
    expect(written, ['${_MemoryFileStore.rootPath}/lib/main.dart']);
    expect(toolResults(model).last['content'], 'Build succeeded.');
    // Tracing build errors needs the model to think
    expect(model.thinks, everyElement(isTrue));
  });

  test('Fix Build reads the errors alone, and where they lie', () async {
    const root = _MemoryFileStore.rootPath;
    final model = FakeChatModel(chatReplies: [answer('Nothing to change.')]);

    await agentOf(model).fixBuild(
      '$root/macos/Runner.xcodeproj: error: Command CodeSign failed\n'
          '#0      throwToolExit (package:flutter_tools/src/base/common.dart:36:3)\n'
          '<asynchronous suspension>',
      '',
    );

    final request = model.chats.single.last['content'] as String;
    expect(request, contains('macos/Runner.xcodeproj: error: Command'));
    expect(request, isNot(contains(root)));
    expect(request, isNot(contains('throwToolExit')));
    expect(request, contains(AiStrings.aiBuildErrorsIn('macos')));
  });

  test('cancel stops the agent before its next model request', () async {
    final model = FakeChatModel(
      chatReplies: [toolCall('check_build', {}), answer('never sent')],
    );
    late CodeEditAgent agent;
    agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async {
          agent.cancel();
          return '';
        },
      ),
    );

    await expectLater(
      agent.fixBuild("Expected ';'", ''),
      throwsA(isA<AiCancelledException>()),
    );
    expect(model.chats, hasLength(1));
  });

  test('a cancelled token given to the agent stops it', () async {
    final model = FakeChatModel(chatReplies: [answer('never sent')]);
    final agent = agentOf(model, cancelToken: AiCancelToken()..cancel());

    await expectLater(
      agent.edit('fix it', const []),
      throwsA(isA<AiCancelledException>()),
    );
    expect(model.chats, isEmpty);
  });

  test(
    'makes a requested change in the files, with the chat as context',
    () async {
      final model = FakeChatModel(
        chatReplies: [
          toolCall('replace_in_file', {
            'path': 'lib/main.dart',
            'old_text': 'print(1)',
            'new_text': 'print(2);',
          }),
          answer('Changed lib/main.dart.'),
        ],
      );

      final summary = await agentOf(model).edit('fix 1', [
        ChatMessage(content: 'D.R.Y. Review', isUser: true),
        ChatMessage(content: '1. main prints the wrong value', isUser: false),
      ]);

      expect(summary, 'Changed lib/main.dart.');
      expect(store.files['lib/main.dart'], 'void main() { print(2); }');
      final sent = model.chats.last;
      expect(
        [for (final m in sent) m['role']],
        ['system', 'user', 'assistant', 'user', 'assistant', 'tool'],
      );
      expect(sent[3]['content'], 'fix 1');
    },
  );

  test('refuses paths outside the project', () async {
    final model = FakeChatModel(
      chatReplies: [
        toolCall('write_file', {'path': '../escape.dart', 'content': ''}),
        answer('done'),
      ],
    );

    await agentOf(model).fixBuild('error', '');

    expect(
      toolResults(model).single['content'],
      contains('outside the project'),
    );
    expect(written, isEmpty);
    expect(store.files.keys, ['lib/main.dart']);
  });

  test('lists and reads project files, writing new ones', () async {
    final model = FakeChatModel(
      chatReplies: [
        toolCall('list_files', {'path': '.'}),
        toolCall('read_file', {'path': 'lib/main.dart'}),
        toolCall('write_file', {
          'path': 'lib/new.dart',
          'content': 'class A {}',
        }),
        answer('done'),
      ],
    );
    final agent = agentOf(model);

    await agent.edit('add A', const []);

    expect(agent.projectPath, _MemoryFileStore.rootPath);
    expect(
      [for (final result in toolResults(model)) result['content']],
      ['lib/main.dart', 'void main() { print(1) }', 'Saved lib/new.dart.'],
    );
    expect(store.files['lib/new.dart'], 'class A {}');
  });

  test('runs FIDE quick fixes through run_quick_fix', () async {
    final ran = <QuickFix>[];
    final agent = CodeEditAgent(
      FakeChatModel(),
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        runQuickFix: (fix, {analyzerOnly = false}) async {
          ran.add(fix);
          return 'Made constants of 3 strings in 1 files';
        },
      ),
    );
    final skill = agent.skills
        .of(edits: true, fixes: [QuickFix.makeConstants])
        .singleWhere((skill) => skill.name == 'run_quick_fix');

    expect(
      await skill.run({'name': 'makeConstants'}),
      'Made constants of 3 strings in 1 files',
    );
    expect(ran, [QuickFix.makeConstants]);
    expect(() => skill.run({'name': 'rewriteAll'}), throwsFormatException);
    // Only the fixes offered run
    expect(
      () => skill.run({'name': QuickFix.upgradePackages.name}),
      throwsFormatException,
    );
    // None without a request naming one, nor when answering, nor when
    // the caller runs none
    List<String> names({required bool edits}) => [
      for (final skill in agent.skills.of(
        edits: edits,
        fixes: edits ? const [] : QuickFix.values,
      ))
        skill.name,
    ];
    expect(names(edits: true), isNot(contains('run_quick_fix')));
    expect(names(edits: false), isNot(contains('run_quick_fix')));
    expect(
      agentOf(FakeChatModel()).skills
          .of(edits: true, fixes: QuickFix.values)
          .map((s) => s.name),
      isNot(contains('run_quick_fix')),
    );
  });

  test('reads a long file in parts, saying how to read on', () async {
    final lines = [
      for (var line = 1; line <= 2000; line++) 'final value$line = $line;',
    ];
    store.files['lib/long.dart'] = lines.join('\n');
    final agent = agentOf(FakeChatModel());

    final first = await agent.tools.readFile('lib/long.dart');
    final shownLines = first.split('\n').length - 1;
    expect(first, startsWith('final value1 = 1;\n'));
    expect(first.length, lessThan(AppMetric.aiReadFileChars + 100));
    expect(first, contains('start_line ${shownLines + 1}'));

    final next = await agent.tools.readFile(
      'lib/long.dart',
      startLine: shownLines + 1,
    );
    expect(next, startsWith('final value${shownLines + 1} = '));
    // A file that fits comes whole, exactly, for replace_in_file
    expect(
      await agent.tools.readFile('lib/main.dart'),
      'void main() { print(1) }',
    );
  });

  test('finds code with search', () async {
    final found = await agentOf(FakeChatModel()).tools.search('print');

    expect(found, 'lib/main.dart:1: void main() { print(1) }');
    expect(
      await agentOf(FakeChatModel()).tools.search('missing'),
      startsWith('No match for "missing".'),
    );
  });

  test('finds where a name is declared, not where it is used', () async {
    store.files
      ..['lib/analyzer.dart'] = [
        '/// Runs the analysis.',
        'class DartAnalyzer {',
        '  const DartAnalyzer();',
        '',
        '  int analyze(String root) => 0;',
        '}',
      ].join('\n')
      ..['lib/main.dart'] = 'final analyzer = const DartAnalyzer();';
    final tools = agentOf(FakeChatModel()).tools;

    expect(
      await tools.findDeclaration('DartAnalyzer'),
      'lib/analyzer.dart:2-6: class DartAnalyzer: class DartAnalyzer {\n'
      'lib/analyzer.dart:3-3: constructor DartAnalyzer: '
      'const DartAnalyzer();',
    );
    expect(
      await tools.findDeclaration('DartAnalyzer.analyze'),
      'lib/analyzer.dart:5-5: method DartAnalyzer.analyze: '
      'int analyze(String root) => 0;',
    );
    expect(
      await tools.findDeclaration('Missing'),
      startsWith('No declaration of Missing'),
    );
  });

  test('outlines a Dart file with the lines of each declaration', () async {
    store.files['lib/shape.dart'] = [
      'enum Shape {',
      '  circle;',
      '',
      '  double get area => 0;',
      '}',
      '',
      'void draw() {}',
    ].join('\n');
    final tools = agentOf(FakeChatModel()).tools;

    expect(
      await tools.outlineFile('lib/shape.dart'),
      'lib/shape.dart, 7 lines; read a part with read_file and start_line:\n'
      '1-5: enum Shape\n'
      '2-2:   enum value circle\n'
      '4-4:   getter area\n'
      '7-7: function draw',
    );
    expect(tools.outlineFile('pubspec.yaml'), throwsFormatException);
  });

  test('ranks the declarations of a kind across the project', () async {
    store.files
      ..['lib/cart.dart'] = [
        'class Cart {',
        '  void add() {}',
        '  int get totalWithShipping => 0;',
        '}',
      ].join('\n')
      ..['lib/main.dart'] = ['void main() {', '  print(1);', '}'].join('\n')
      ..['test/cart_test.dart'] = 'void testEverythingAtOnce() {}';
    // A hook holding what can't cross isolates, as the app's do, so the
    // parsing isolate must be sent nothing of the agent
    final port = ReceivePort();
    addTearDown(port.close);
    final tools = CodeEditAgent(
      FakeChatModel(),
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async => '${port.hashCode}',
      ),
    ).tools;

    final functions = await tools.project.projectDeclarations('function');
    expect(
      functions,
      startsWith(
        '3 declarations of kind "function" under lib, in 2 files: '
        '1 method, 1 getter, 1 function.\n'
        'Longest names:\n'
        '- Cart.totalWithShipping (getter, 17 characters): lib/cart.dart:3\n',
      ),
    );
    expect(
      functions,
      contains('Most lines:\n- main (function, 3 lines): lib/main.dart:1-3'),
    );
    expect(functions, isNot(contains('testEverythingAtOnce')));
    expect(
      await tools.project.projectDeclarations('function', folder: 'test'),
      contains('testEverythingAtOnce'),
    );
    expect(
      await tools.project.projectDeclarations('any', nameHolds: 'CART'),
      startsWith('1 declaration of kind "any" under lib, in 2 files: 1 class.'),
    );
    expect(tools.project.projectDeclarations('widgets'), throwsFormatException);
  });

  test('tool results name the call they answer', () async {
    final model = FakeChatModel(
      chatReplies: [
        {
          'role': 'assistant',
          'content': '',
          'tool_calls': [
            {
              'id': 'call_1',
              'function': {
                'name': 'read_file',
                'arguments': {'path': 'lib/main.dart'},
              },
            },
          ],
        },
        answer('done'),
      ],
    );

    await agentOf(model).edit('look', const []);

    expect(toolResults(model).single['tool_call_id'], 'call_1');
  });

  test(
    'drops earlier tool output once the conversation outgrows the budget',
    () async {
      final big = 'x' * (AppMetric.aiDroppableOutputChars * 10);
      store.files['lib/big.dart'] = big;
      final model = FakeChatModel(
        contextBudget: AppMetric.aiDroppableOutputChars,
        chatReplies: [
          toolCall('read_file', {'path': 'lib/big.dart'}),
          toolCall('write_file', {'path': 'lib/copy.dart', 'content': big}),
          toolCall('check_build', {}),
          answer('Copied.'),
        ],
      );

      await agentOf(model).edit('copy big', const []);

      // The latest reply's call keeps its output
      final second = model.chats[1];
      expect(second.last['content'], big);
      // The step after drops it
      final third = model.chats[2];
      final read = third.firstWhere((m) => m['role'] == 'tool');
      expect(read['content'], contains('call read_file again'));
      // and the step after the write drops the content it wrote
      final write = model.chats[3].firstWhere(
        (m) =>
            m['role'] == 'assistant' && '${m['tool_calls']}'.contains('write'),
      );
      final arguments =
          (write['tool_calls'] as List).single['function']['arguments'] as Map;
      expect(arguments['content'], '(${big.length} characters)');
      expect(arguments['path'], 'lib/copy.dart');
      // Without a budget, the conversation stays whole
      final unbounded = FakeChatModel(
        chatReplies: [
          toolCall('read_file', {'path': 'lib/big.dart'}),
          answer('Read.'),
        ],
      );
      await agentOf(unbounded).edit('read big', const []);
      expect(toolResults(unbounded).single['content'], big);
    },
  );

  test(
    'answers a question reading the code, with no tool that writes',
    () async {
      final model = FakeChatModel(chatReplies: [answer('4')]);

      expect(await agentOf(model).answer('2+2=', const []), '4');

      expect(model.toolNames.single, [
        'list_files',
        'search',
        'read_file',
        'outline_file',
        'project_declarations',
        'package_usage',
      ]);
      expect(model.chats.single.first['content'], contains('never change'));
      expect(written, isEmpty);
    },
  );

  test('runs the commands FIDE allows through run_command', () async {
    final ran = <(String, String)>[];
    final steps = <String>[];
    final model = FakeChatModel(
      chatReplies: [
        toolCall('run_command', {
          'command': 'flutter pub upgrade google_sign_in_ios',
        }),
        toolCall('run_command', {'command': 'pod install', 'folder': 'ios'}),
        toolCall('run_command', {'command': 'cd ios && pod install'}),
        toolCall('run_command', {'command': 'pod install', 'folder': '..'}),
        answer('Upgraded google_sign_in_ios.'),
      ],
    );
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: steps.add,
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        runCommand: (command, directory) async {
          ran.add((command.line, directory));
          return '${command.line} succeeded.';
        },
      ),
    );

    final summary = await agent.edit(
      'upgrade google_sign_in_ios for Firebase iOS SDK 13',
      const [],
    );

    expect(summary, 'Upgraded google_sign_in_ios.');
    expect(ran, [
      ('flutter pub upgrade google_sign_in_ios', _MemoryFileStore.rootPath),
      ('pod install', '${_MemoryFileStore.rootPath}/ios'),
    ]);
    expect(
      steps.first,
      '💻 run_command flutter pub upgrade google_sign_in_ios',
    );
    final results = [
      for (final result in toolResults(model)) result['content'] as String,
    ];
    expect(results[0], 'flutter pub upgrade google_sign_in_ios succeeded.');
    // A chained command or a folder outside the project runs nothing
    expect(results[2], startsWith('Error: Run one command per call'));
    expect(results[3], 'Error: .. is outside the project');
  });

  test('offers run_command and rename_file only for edits, when the caller '
      'runs them', () {
    List<String> names(CodeEditAgent agent, {required bool edits}) => [
      for (final skill in agent.skills.of(edits: edits)) skill.name,
    ];
    final running = CodeEditAgent(
      FakeChatModel(),
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        runCommand: (command, _) async => command.line,
        renameFile: (_, to) async => [to],
      ),
    );
    const callerRun = ['run_command', 'rename_file'];

    expect(names(running, edits: true), containsAll(callerRun));
    // Answering a question only reads
    for (final name in callerRun) {
      expect(names(running, edits: false), isNot(contains(name)));
      expect(
        names(agentOf(FakeChatModel()), edits: true),
        isNot(contains(name)),
      );
    }
  });

  test('a file written as a copy of another asks for rename_file', () async {
    const code =
        "import 'package:flutter/widgets.dart';\n\n"
        'Widget adaptiveLandscape() => const SizedBox();\n';
    store.files['lib/widgets/adaptive_landsacpe.dart'] = code;
    final model = FakeChatModel(
      chatReplies: [
        for (final path in [
          'lib/widgets/adaptive_landscape.dart',
          'lib/widgets/adaptive_landsacpe.dart',
        ])
          toolCall('write_file', {'path': path, 'content': code}),
        answer('Done.'),
      ],
    );
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (path) async => written.add(path),
        checkBuild: () async => '',
        renameFile: (_, to) async => [to],
      ),
    );

    await agent.edit('fix the typo in its name', const []);

    final results = [
      for (final result in toolResults(model)) result['content'] as String,
    ];
    expect(
      results[0],
      'Error: lib/widgets/adaptive_landscape.dart would be a copy of '
      'lib/widgets/adaptive_landsacpe.dart: call rename_file to rename or '
      'move it.',
    );
    // Writing a file over itself is no copy
    expect(results[1], startsWith('Saved'));
    expect(store.files, isNot(contains('lib/widgets/adaptive_landscape.dart')));
  });

  test('renames files through rename_file, imports following them', () async {
    const root = _MemoryFileStore.rootPath;
    final renamed = <(String, String)>[];
    final steps = <String>[];
    final model = FakeChatModel(
      chatReplies: [
        toolCall('rename_file', {
          'path': 'lib/widgets/adaptive_landsacpe.dart',
          'new_path': 'lib/widgets/adaptive_landscape.dart',
        }),
        toolCall('rename_file', {
          'path': 'assets/logo.png',
          'new_path': 'assets/brand/logo.png',
        }),
        toolCall('rename_file', {
          'path': 'lib/main.dart',
          'new_path': 'lib/app.dart',
        }),
        answer('Renamed adaptive_landsacpe.dart.'),
      ],
    );
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: steps.add,
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        renameFile: (from, to) async {
          if (p.basename(to) == 'app.dart') {
            throw StateError('lib/app.dart already exists');
          }
          renamed.add((from, to));
          return [
            if (p.extension(to) == '.dart') ...[
              to,
              '$root/lib/screens/editor.dart',
              '$root/test/widgets_test.dart',
            ],
          ];
        },
      ),
    );

    final summary = await agent.edit(
      'fix the typo in that file name',
      const [],
    );

    expect(summary, 'Renamed adaptive_landsacpe.dart.');
    expect(renamed, [
      (
        '$root/lib/widgets/adaptive_landsacpe.dart',
        '$root/lib/widgets/adaptive_landscape.dart',
      ),
      ('$root/assets/logo.png', '$root/assets/brand/logo.png'),
    ]);
    expect(
      steps.first,
      '🏷️ rename_file lib/widgets/adaptive_landsacpe.dart → '
      'lib/widgets/adaptive_landscape.dart',
    );
    final results = [
      for (final result in toolResults(model)) result['content'] as String,
    ];
    expect(
      results[0],
      'Renamed lib/widgets/adaptive_landsacpe.dart to '
      'lib/widgets/adaptive_landscape.dart, and pointed the imports of 2 '
      'other files at it.',
    );
    expect(
      results[1],
      'Renamed assets/logo.png to assets/brand/logo.png; no other file '
      'imports it.',
    );
    // A name taken renames nothing, and the model is told
    expect(results[2], 'Error: lib/app.dart already exists');
  });

  test('renames a declaration and its uses through rename_symbol', () async {
    const root = _MemoryFileStore.rootPath;
    store.files
      ..['lib/cart.dart'] = 'class Cart {\n  void add() {}\n}'
      ..['lib/list.dart'] = 'class Items {\n  void add() {}\n}';
    final renamed = <(String, int, int, String)>[];
    final steps = <String>[];
    final model = FakeChatModel(
      chatReplies: [
        toolCall('rename_symbol', {'name': 'Cart.add', 'new_name': 'addItem'}),
        toolCall('rename_symbol', {'name': 'add', 'new_name': 'put'}),
        toolCall('rename_symbol', {'name': 'Missing', 'new_name': 'Found'}),
        answer('Renamed Cart.add to addItem.'),
      ],
    );
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: steps.add,
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        renameSymbol:
            (path, {required line, required column, required newName}) async {
              renamed.add((path, line, column, newName));
              return ['$root/test/cart_test.dart', '$root/lib/cart.dart'];
            },
      ),
    );

    // Saying more than the rename, the request is the model's
    final summary = await agent.edit(
      'Rename Cart.add to addItem, as it adds an item',
      const [],
    );

    expect(summary, 'Renamed Cart.add to addItem.');
    // Where the declaration starts, which the analysis finds it at
    expect(renamed, [('lib/cart.dart', 2, 3, 'addItem')]);
    expect(steps.first, '🏷️ rename_symbol Cart.add → addItem');
    final results = [
      for (final result in toolResults(model)) result['content'] as String,
    ];
    expect(
      results[0],
      'Renamed Cart.add (lib/cart.dart:2) to addItem in 2 files, checked '
      'to compile:\nlib/cart.dart\ntest/cart_test.dart',
    );
    // A name declared twice or nowhere renames nothing, and says why
    expect(results[1], startsWith('Error: add is declared 2 times'));
    expect(results[2], startsWith('Error: No declaration of Missing'));
  });

  test('a request that is only a rename is made by code, no model', () async {
    const root = _MemoryFileStore.rootPath;
    store.files
      ..['lib/cart.dart'] = 'class Cart {\n  void add() {}\n}'
      ..['lib/list.dart'] = 'class Items {\n  void add() {}\n}';
    final renamed = <String>[];
    final model = FakeChatModel(chatReplies: [answer('Renamed it.')]);
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        renameSymbol:
            (path, {required line, required column, required newName}) async {
              renamed.add(path);
              return ['$root/$path'];
            },
      ),
    );

    // The file named picks one of the declarations
    final reply = await agent.edit(
      'Rename add to put in lib/list.dart',
      const [],
    );

    expect(reply, startsWith('Renamed Items.add (lib/list.dart:2) to put'));
    expect(renamed, ['lib/list.dart']);
    expect(model.chats, isEmpty);

    // A rename code can't make, here of a name declared twice, is the
    // model's
    final left = await agent.edit('Rename add to put', const []);

    expect(left, 'Renamed it.\n\n${CodeEditAgent.noFileChangedNote}');
    expect(renamed, hasLength(1));
  });

  /// An agent whose [model] answers, changing platforms through [change],
  /// told the platform and whether it is added.
  CodeEditAgent platformAgentOf(
    FakeChatModel model,
    Future<String> Function(FlutterPlatform platform, {required bool adds})
    change,
  ) => CodeEditAgent(
    model,
    files: store,
    hooks: CodeEditHooks(
      onStep: (_) {},
      onFileWritten: (_) async {},
      checkBuild: () async => '',
      addPlatform: (platform) => change(platform, adds: true),
      removePlatform: (platform) => change(platform, adds: false),
    ),
  );

  test('a request that is only a platform is made by code, no model', () async {
    final changes = <(FlutterPlatform, bool)>[];
    final model = FakeChatModel(chatReplies: [answer('Did both.')]);
    final agent = platformAgentOf(model, (platform, {required adds}) async {
      changes.add((platform, adds));
      return 'Changed ${platform.displayName}.';
    });

    expect(
      await agent.edit('Add web support to this app', const []),
      'Changed Web.',
    );
    expect(
      await agent.edit('Remove Linux support from this app', const []),
      'Changed Linux.',
    );
    expect(changes, [
      (FlutterPlatform.web, true),
      (FlutterPlatform.linux, false),
    ]);
    expect(model.chats, isEmpty);

    // A request for more than one platform is the model's
    await agent.edit('Add Windows and Linux', const []);

    expect(model.chats, hasLength(1));
    expect(changes, hasLength(2));
  });

  test('a platform code will not remove is told, not left to the model '
      'deleting its files', () async {
    final model = FakeChatModel(chatReplies: [answer('Deleted it.')]);
    final agent = platformAgentOf(
      model,
      (_, {required adds}) async => throw StateError('Android was not removed'),
    );

    final reply = await agent.edit('Remove Android', const []);

    expect(reply, contains('Android was not removed'));
    expect(reply, endsWith(CodeEditAgent.noFileChangedNote));
    expect(model.chats, isEmpty);
  });

  test('the platform tools are offered to edits about platforms alone, '
      'naming those they know', () async {
    final model = FakeChatModel(
      chatReplies: [
        toolCall('add_platform', {'platform': 'Windows'}),
        toolCall('add_platform', {'platform': 'fuchsia'}),
        answer('Added Windows.'),
      ],
    );
    final added = <FlutterPlatform>[];
    final agent = platformAgentOf(model, (platform, {required adds}) async {
      added.add(platform);
      return 'Added.';
    });
    List<String> offered(String request, {required bool edits}) => [
      for (final skill in agent.skills.of(edits: edits, request: request))
        skill.name,
    ];
    const tools = ['add_platform', 'remove_platform'];

    expect(offered('Add Windows and Linux', edits: true), containsAll(tools));
    for (final tool in tools) {
      expect(offered('Add a reset button', edits: true), isNot(contains(tool)));
      expect(
        offered('Does this app support Windows?', edits: false),
        isNot(contains(tool)),
      );
    }

    await agent.edit('Add Windows and Linux', const []);

    expect(added, [FlutterPlatform.windows]);
    final results = [
      for (final result in toolResults(model)) result['content'],
    ];
    expect(results.first, 'Added.');
    expect(results.last, startsWith('Error: '));
    expect(results.last, contains('windows'));
  });

  test('offers a whole-project fix only when the request names it', () async {
    final model = FakeChatModel(
      chatReplies: [answer('Done.'), answer('Done.')],
    );
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        runQuickFix: (_, {analyzerOnly = false}) async => 'Done.',
      ),
    );

    await agent.edit('localize the strings of main', const []);
    await agent.edit('fix the overflow in main', const []);

    expect(model.toolNames.first, contains('run_quick_fix'));
    expect(model.chats.first.first['content'], contains('Localize Strings'));
    expect(model.toolNames.last, isNot(contains('run_quick_fix')));
    expect(model.toolNames.last, contains('replace_in_file'));
  });

  test('every tool takes a parameter, so no call is left unclosed', () {
    // qwen3-coder can leave a call with no parameter unclosed, which
    // Ollama then fails to read
    for (final skill in agentOf(FakeChatModel()).skills.of(edits: true)) {
      final parameters = skill.toTool()['function']['parameters'] as Map;
      expect(parameters['required'], isNotEmpty, reason: skill.name);
    }
  });

  test('a call repeated with nothing changed is told, then stopped', () async {
    var checks = 0;
    final model = FakeChatModel(
      chatReplies: [
        for (var i = 0; i < 4; i++) toolCall('check_build', {'changes': 'x'}),
        answer('never reached'),
      ],
    );
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async {
          checks++;
          return '';
        },
      ),
    );

    final summary = await agent.edit('fix main', const []);

    // Checked once: the repeats get the earlier result, with a note
    expect(checks, 1);
    expect(toolResults(model)[1]['content'], contains('nothing changed'));
    expect(summary, startsWith('Stopped'));
    expect(model.chats, hasLength(1 + AppMetric.aiMaxRepeatedCalls));
  });

  test('a question stopped reading is answered from what was read', () async {
    final model = FakeChatModel(
      chatReplies: [
        for (var i = 0; i <= AppMetric.aiMaxRepeatedCalls; i++)
          toolCall('read_file', {'path': 'lib/main.dart'}),
        // A call it still writes is left out
        {
          ...toolCall('read_file', {'path': 'lib/main.dart'}),
          'content': 'print(1) lacks a semicolon.',
        },
      ],
    );

    final reply = await agentOf(model).answer('find all typos', const []);

    // Asked once more, offered no tool, after the repeated reads, and
    // told the user it covers only what it read
    expect(reply, startsWith('print(1) lacks a semicolon.\n\n'));
    expect(reply, contains('may miss other problems.)'));
    expect(model.toolNames.last, isEmpty);
    expect(model.chats.last.last['content'], contains('Call no more tools'));
  });

  test('a plan given as the answer is reported, not shown', () async {
    final model = FakeChatModel(
      chatReplies: [
        answer('I need to find a typo. Let me search for it.'),
        answer('I haven\'t found a typo yet. Let me check a few more files.'),
      ],
    );

    final first = await agentOf(model).answer('find a typo', const []);
    final second = await agentOf(model).answer('find a typo', const []);

    expect(first, startsWith('No answer: the AI stopped before finding one'));
    expect(second, startsWith('No answer: the AI stopped before finding one'));
  });

  test('a short answer naming a next step in its middle is shown', () async {
    const answers = [
      'The first pair to repeat is 26. Let me know if you meant another.',
      'It is 26. I will add it repeats at places 21 and 22. None is sooner.',
    ];
    final model = FakeChatModel(
      chatReplies: [for (final text in answers) answer(text)],
    );

    for (final text in answers) {
      expect(await agentOf(model).answer('which pair?', const []), text);
    }
  });

  test('an answer says how many files it read', () async {
    final model = FakeChatModel(
      chatReplies: [
        toolCall('read_file', {'path': 'lib/main.dart'}),
        toolCall('read_file', {'path': 'lib/main.dart'}),
        answer('It prints 1.'),
      ],
    );

    final reply = await agentOf(model)
        .answer('what does main print?', const []);

    expect(reply, 'It prints 1.\n\n(Read 1 file to answer.)');
  });

  test('repeated calls do not use up the answer rounds', () async {
    final model = FakeChatModel(
      chatReplies: [
        for (var i = 0; i < AppMetric.aiMaxAnswerRounds - 2; i++)
          toolCall('search', {'text': 'step $i'}),
        toolCall('read_file', {'path': 'lib/main.dart'}),
        toolCall('read_file', {'path': 'lib/main.dart'}),
        toolCall('read_file', {'path': 'lib/main.dart'}),
        answer('It prints 1.'),
      ],
    );

    final reply = await agentOf(model)
        .answer('what does main print?', const []);

    expect(reply, startsWith('It prints 1.'));
  });

  test(
    'an answer that corrects itself aloud is not taken as the answer',
    () async {
      final model = FakeChatModel(
        chatReplies: [
          answer(
            'The typo is in landsacpe. Wait, let me be precise: it is acpe.',
          ),
        ],
      );

      final reply = await agentOf(model).answer('find a typo', const []);

      expect(reply, startsWith('No answer: the AI stopped before finding one'));
    },
  );

  test('an answer repeating one line is reported as a loop', () async {
    final model = FakeChatModel(
      chatReplies: [
        answer('The typo is here.\n${'static const double x = 4.0;\n' * 5}'),
      ],
    );

    final reply = await agentOf(model).answer('find a typo', const []);

    expect(reply, startsWith('No answer: the AI repeated itself'));
  });

  test('a question is answered with the tools, not earlier messages', () async {
    final model = FakeChatModel(chatReplies: [answer('Nothing else.')]);

    await agentOf(model).answer('there are more typos', [
      ChatMessage(content: 'fix it', isUser: true),
      ChatMessage(
        content: 'Renamed lib/widgets/adaptive_landsacpe.dart.',
        isUser: false,
      ),
    ]);

    final prompt = model.chats.single.first['content'] as String;
    expect(prompt, contains('never report changes made in earlier turns'));
  });

  test('a question searches only for words it was asked or listed', () async {
    final model = FakeChatModel(
      chatReplies: [
        toolCall('search', {'text': 'recieve'}),
        toolCall('list_files', {'path': '.'}),
        toolCall('search', {'text': 'main'}),
        answer('Nothing.'),
      ],
    );

    await agentOf(model).answer('find a typo in this project', const []);

    final results = [
      for (final result in toolResults(model)) result['content'] as String,
    ];
    expect(results.first, startsWith('Not searched: "recieve"'));
    expect(results.last, contains('lib/main.dart:1:'));
  });

  test('a question for one match stopped early gets no note', () async {
    final model = FakeChatModel(
      chatReplies: [
        for (var i = 0; i < AppMetric.aiMaxAnswerRounds; i++)
          toolCall('search', {'text': 'step $i'}),
        answer('The typo is in lib/a.dart.'),
      ],
    );

    final reply = await agentOf(model)
        .answer('find a typo in this project', const []);

    expect(reply, 'The typo is in lib/a.dart.');
  });

  test('an edit that changed no file says so under its claim', () async {
    final model = FakeChatModel(
      chatReplies: [answer('Fixed the typo in lib/main.dart.')],
    );

    final summary = await agentOf(model).edit('fix the typo', const []);

    expect(summary, 'Fixed the typo in lib/main.dart.\n\nNo file was changed.');
  });

  test('caps the replies of questions, not of edits', () async {
    final model = FakeChatModel(chatReplies: [answer('4'), answer('Done.')]);

    await agentOf(model).answer('2+2=', const []);
    await agentOf(model).edit('fix it', const []);

    // An edit may write a whole file, so its cap is far larger
    expect(model.maxTokens, [
      AppMetric.aiAnswerMaxTokens,
      AppMetric.aiEditMaxTokens,
    ]);
  });

  test('a last answer that is only a call is asked for again', () async {
    final model = FakeChatModel(
      chatReplies: [
        for (var i = 0; i <= AppMetric.aiMaxRepeatedCalls; i++)
          toolCall('read_file', {'path': 'lib/main.dart'}),
        toolCall('read_file', {'path': 'lib/app.dart'}),
        answer('print(1) lacks a semicolon.'),
      ],
    );

    final reply = await agentOf(model).answer('find all typos', const []);

    expect(reply, startsWith('print(1) lacks a semicolon.\n\n'));
    expect(model.toolNames.last, isEmpty);
    expect(model.chats.last.last['content'], contains('was a tool call'));
  });

  test('a question past its steps is answered, else stopped', () async {
    final model = FakeChatModel(
      chatReplies: [
        for (var i = 0; i < AppMetric.aiMaxAnswerRounds; i++)
          toolCall('search', {'text': 'step $i'}),
        answer(''),
      ],
    );

    final reply = await agentOf(model).answer('find all typos', const []);

    expect(model.chats, hasLength(AppMetric.aiMaxAnswerRounds + 1));
    expect(reply, startsWith('Stopped after'));
  });

  test('a change in between makes the same call run again', () async {
    var checks = 0;
    final model = FakeChatModel(
      chatReplies: [
        toolCall('check_build', {'changes': 'first'}),
        toolCall('replace_in_file', {
          'path': 'lib/main.dart',
          'old_text': 'print(1)',
          'new_text': 'print(1);',
        }),
        toolCall('check_build', {'changes': 'second'}),
        answer('Done.'),
      ],
    );
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async {
          checks++;
          return '';
        },
      ),
    );

    expect(await agent.edit('fix main', const []), 'Done.');
    expect(checks, 2);
  });

  test('each step starts with the icon of its action', () async {
    final steps = <String>[];
    final model = FakeChatModel(
      chatReplies: [
        toolCall('read_file', {'path': 'lib/main.dart'}),
        toolCall('replace_in_file', {
          'path': 'lib/main.dart',
          'old_text': 'print(1)',
          'new_text': 'print(1);',
        }),
        toolCall('check_build', {'changes': 'Added a semicolon'}),
        toolCall('delete_everything', {'path': '.'}),
        answer('Done.'),
      ],
    );
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: steps.add,
        onFileWritten: (_) async {},
        checkBuild: () async => '',
      ),
    );

    await agent.edit('fix main', const []);

    expect(steps, [
      '👓 read_file lib/main.dart',
      '✏️ replace_in_file lib/main.dart',
      '🔨 check_build Added a semicolon',
      '${AiSkill.unknownIcon} delete_everything .',
    ]);
  });

  test(
    'an edit answers with its lines, so the file needn\'t be read again',
    () async {
      store.files['lib/long.dart'] = [
        for (var line = 1; line <= 20; line++) 'line $line',
      ].join('\n');

      final result = await agentOf(FakeChatModel()).tools.edits
          .replaceInFile('lib/long.dart', 'line 10', 'line ten');

      expect(result, startsWith('Saved lib/long.dart. Now lines 7 to 13:'));
      expect(result, contains('line 9\nline ten\nline 11'));
      expect(result, isNot(contains('line 6\n')));
    },
  );

  test('a replace it can\'t make says where the text is', () async {
    store.files['lib/twice.dart'] = [
      for (var line = 1; line <= 20; line++)
        line == 5 || line == 15 ? '  return a.cut();' : 'line $line',
    ].join('\n');
    final agent = agentOf(FakeChatModel());

    // Twice: both places shown, numbered
    await expectLater(
      agent.tools.edits.replaceInFile('lib/twice.dart', 'return a.cut();', 'x'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          allOf(
            contains('occurs 2 times'),
            contains('lines 2 to 8:'),
            contains('lines 12 to 18:'),
          ),
        ),
      ),
    );
    // Wrong indentation: where its first line is
    await expectLater(
      agent.tools.edits.replaceInFile(
        'lib/twice.dart',
        'line 9\n  line 10',
        'x',
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          allOf(contains('not found'), contains('lines 6 to 12:')),
        ),
      ),
    );
    // Every occurrence, when asked
    expect(
      await agent.tools.edits.replaceInFile(
        'lib/twice.dart',
        'return a.cut();',
        'return a.trim();',
        all: true,
      ),
      contains('Replaced 2 occurrences'),
    );
    expect(store.files['lib/twice.dart'], isNot(contains('cut')));
  });

  test('a text on many lines shows only the places the hint holds', () async {
    store.files['lib/many.dart'] = [
      for (var line = 1; line <= 1000; line++) '}',
    ].join('\n');

    await expectLater(
      agentOf(FakeChatModel()).tools.edits
          .replaceInFile('lib/many.dart', '}', 'x'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          allOf(
            contains('occurs 1000 times'),
            contains('lines 1 to 4:'),
            hasLength(AppMetric.aiEditHintChars + '…'.length),
          ),
        ),
      ),
    );
  });

  test('build errors come with the line of code they point to', () async {
    store.files['lib/main.dart'] = 'void main() {\n  final a = b;\n}';
    final model = FakeChatModel(
      chatReplies: [
        toolCall('check_build', {'changes': 'x'}),
        answer('Seen.'),
      ],
    );
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async =>
            "lib/main.dart:2: Undefined name 'b'.\n"
            "lib/main.dart:2:13: Error: Undefined name 'b'.\n"
            'lib/gone.dart:1: Missing file.',
      ),
    );

    await agent.edit('fix main', const []);

    expect(
      toolResults(model).single['content'],
      "lib/main.dart:2: Undefined name 'b'.\n"
      '    2 | final a = b;\n'
      "lib/main.dart:2:13: Error: Undefined name 'b'.\n"
      '    2 | final a = b;\n'
      'lib/gone.dart:1: Missing file.',
    );
  });

  group('find_references', () {
    const cart = 'class Cart {\n  void add() {}\n}';
    const home = [
      'class Home {', // 1
      '  void build() {', // 2
      '    Cart().add();', // 3
      '  }', // 4
      '}', // 5
    ];

    /// Uses the analyzer would resolve: `add` called once, in Home.build.
    Future<List<SearchResult>> uses(String path, int line, int column) async {
      expect((path, line, column), ('lib/cart.dart', 2, 3));
      return [
        SearchResult(
          location: const SourceLocation('/project/lib/home.dart', 3),
          lineContent: home[2],
          matchStart: 11,
          matchEnd: 14,
        ),
      ];
    }

    setUp(() {
      store.files
        ..['lib/cart.dart'] = cart
        ..['lib/home.dart'] = home.join('\n');
    });

    test('lists each use with the declaration holding it', () async {
      final found = await agentOf(FakeChatModel()).tools.project
          .findReferences('Cart.add', uses);

      expect(
        found,
        'Cart.add (lib/cart.dart:2) has 1 use in 1 file:\n'
        'lib/home.dart:3 (in Home.build): Cart().add();',
      );
    });

    test('asks for one of several declarations of a name', () async {
      store.files['lib/list.dart'] = 'class Items {\n  void add() {}\n}';

      final found = await agentOf(FakeChatModel()).tools.project
          .findReferences('add', uses);

      expect(found, startsWith('add is declared 2 times; call again'));
      expect(found, contains('Cart.add (lib/cart.dart:2)'));
      expect(found, contains('Items.add (lib/list.dart:2)'));
    });

    test('says when the project declares no such name', () async {
      final found = await agentOf(FakeChatModel()).tools.project
          .findReferences('Missing', uses);

      expect(found, startsWith('No declaration of Missing'));
    });
  });

  test('the tools FIDE hooks up are offered as their tasks need', () {
    final agent = CodeEditAgent(
      FakeChatModel(),
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        insights: _insightsOf(),
      ),
    );
    List<String> offered(String request, {required bool edits}) => [
      for (final skill in agent.skills.of(edits: edits, request: request))
        skill.name,
    ];
    const topics = ['find_references', 'diagnostics', 'git_changes'];
    for (final edits in [false, true]) {
      List<String> asked(String request) => offered(request, edits: edits);

      // A request gets the topic tools its words name, no other
      for (final topic in [...topics, 'run_tests']) {
        expect(asked('Which class runs dart analyze?'), isNot(contains(topic)));
        expect(asked('Add a reset button'), isNot(contains(topic)));
      }
      expect(
        asked('Which methods call Cart.add?'),
        contains('find_references'),
      );
      expect(asked('What is wrong with cart.dart?'), contains('diagnostics'));
      expect(asked('What changed in lib today?'), contains('git_changes'));
    }
    // Only an edit naming the tests runs them
    expect(
      offered('Make the cart tests pass', edits: true),
      contains('run_tests'),
    );
    expect(
      offered('Why do the cart tests fail?', edits: false),
      isNot(contains('run_tests')),
    );
    // Only an edit asking to rename gets rename_symbol, when FIDE renames
    final renaming = CodeEditAgent(
      FakeChatModel(),
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        renameSymbol: (
          _, {
          required line,
          required column,
          required newName,
        }) async => const [],
      ),
    );
    List<String> renamingOffers(String request, {required bool edits}) => [
      for (final skill in renaming.skills.of(edits: edits, request: request))
        skill.name,
    ];
    expect(
      renamingOffers('Rename Cart.add to addItem', edits: true),
      contains('rename_symbol'),
    );
    expect(
      renamingOffers('Add a reset button', edits: true),
      isNot(contains('rename_symbol')),
    );
    expect(
      renamingOffers('Why was Cart.add renamed?', edits: false),
      isNot(contains('rename_symbol')),
    );
    expect(
      offered('Rename Cart.add', edits: true),
      isNot(contains('rename_symbol')),
    );
    // The settings list every tool, whatever the request
    final catalog = agent.skills.catalog;
    expect(catalog.reading.map((skill) => skill.name), containsAll(topics));
    expect(catalog.changing.map((skill) => skill.name), contains('run_tests'));
  });

  test('the tools reading and fixing by code are offered as asked', () {
    final agent = CodeEditAgent(
      FakeChatModel(),
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        fixSpelling: (_, _) async => const [],
        insights: _insightsOf(),
      ),
    );
    List<String> offered(String request, {required bool edits}) => [
      for (final skill in agent.skills.of(edits: edits, request: request))
        skill.name,
    ];

    expect(
      offered('Find the typos in this project', edits: false),
      allOf(contains('project_findings'), isNot(contains('fix_spelling'))),
    );
    expect(
      offered('Fix the typos in this project', edits: true),
      containsAll(['project_findings', 'fix_spelling']),
    );
    expect(
      offered('Which files import cart.dart?', edits: false),
      contains('file_dependencies'),
    );
    for (final edits in [false, true]) {
      for (final request in [
        'Which class runs dart analyze?',
        'Add a reset button',
      ]) {
        for (final tool in [
          'project_findings',
          'file_dependencies',
          'fix_spelling',
        ]) {
          expect(offered(request, edits: edits), isNot(contains(tool)));
        }
      }
    }
  });

  test('project_findings quotes the code FIDE found of a kind', () async {
    store.files['lib/cart.dart'] = 'class Cart {\n\n\n  void remove() {}\n}';
    final asked = <FindingKind>[];
    final model = FakeChatModel(
      chatReplies: [
        toolCall('project_findings', {'kind': 'bugs'}),
        toolCall('project_findings', {'kind': 'Dead code'}),
        answer('Cart.remove is dead code.'),
      ],
    );
    final steps = <String>[];
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: steps.add,
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        insights: _insightsOf(
          findings: (kind) async {
            asked.add(kind);
            return const [
              QualityIssue(
                label: 'Dead code: 1 issue',
                rootPath: _MemoryFileStore.rootPath,
                findings: [
                  QualityFinding(
                    location: SourceLocation(
                      '${_MemoryFileStore.rootPath}/lib/cart.dart',
                      4,
                    ),
                    text: 'remove',
                  ),
                ],
              ),
            ];
          },
        ),
      ),
    );

    await agent.answer('Is there dead code?', const []);

    expect(asked, [FindingKind.deadCode]);
    expect(steps.last, '🔎 project_findings Dead code');
    final [unknown, found] = toolResults(model);
    expect(unknown['content'], startsWith('Error: Unknown kind "bugs": use'));
    expect(
      found['content'],
      endsWith('  remove: lib/cart.dart:4\n    4 | void remove() {}'),
    );
  });

  test('fix_spelling takes one word and tells the files it wrote', () async {
    final asked = <(String, String)>[];
    final steps = <String>[];
    final model = FakeChatModel(
      chatReplies: [
        toolCall('fix_spelling', {
          'word': 'isAvaiable',
          'correction': 'isAvailable',
        }),
        toolCall('fix_spelling', {
          'word': 'Avaiable',
          'correction': 'Available',
        }),
        answer('Fixed the typo.'),
      ],
    );
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: steps.add,
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        fixSpelling: (word, correction) async {
          asked.add((word, correction));
          return ['${_MemoryFileStore.rootPath}/lib/main.dart'];
        },
      ),
    );

    final reply = await agent.edit('Fix the typos', const []);

    // Its correction takes the case of each place, so both go in lowercase
    expect(asked, [('avaiable', 'available')]);
    expect(steps.last, '✏️ fix_spelling Avaiable → Available');
    final [refused, done] = toolResults(model);
    expect(refused['content'], startsWith('Error: "isAvaiable" is not one'));
    expect(
      done['content'],
      'Corrected "avaiable" to "available" everywhere, in 1 file:\n'
      'lib/main.dart',
    );
    expect(reply, 'Fixed the typo.');
  });

  test('a word fix_spelling finds nowhere changed no file', () async {
    final model = FakeChatModel(
      chatReplies: [
        toolCall('fix_spelling', {'word': 'recieve', 'correction': 'receive'}),
        answer('Fixed the typo.'),
      ],
    );
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        fixSpelling: (_, _) async => const [],
      ),
    );

    final reply = await agent.edit('Fix the typo recieve', const []);

    expect(toolResults(model).single['content'], startsWith('Error: No file'));
    expect(reply, endsWith(CodeEditAgent.noFileChangedNote));
  });

  test('run_tests keeps to the project', () async {
    final ran = <String>[];
    final model = FakeChatModel(
      chatReplies: [
        toolCall('run_tests', {'path': '../other/test'}),
        toolCall('run_tests', {'path': 'test/cart_test.dart'}),
        answer('The tests pass.'),
      ],
    );
    final agent = CodeEditAgent(
      model,
      files: store,
      hooks: CodeEditHooks(
        onStep: (_) {},
        onFileWritten: (_) async {},
        checkBuild: () async => '',
        insights: _insightsOf(
          runTests: (path) async {
            ran.add(path);
            return TestRunOutcome(passed: true, log: OutputLog.empty);
          },
        ),
      ),
    );

    await agent.edit('make the tests pass', const []);

    expect(ran, ['test/cart_test.dart']);
  });
}

/// Insights reading nothing, the tests run through [runTests] and FIDE's
/// findings read through [findings] when given.
AgentInsights _insightsOf({
  Future<List<QualityIssue>> Function(FindingKind kind)? findings,
  Future<TestRunOutcome> Function(String path)? runTests,
}) => AgentInsights(
  findReferences: (_, _, _) async => const [],
  diagnostics: (_) async => const [],
  findings: findings ?? (_) async => const [],
  gitChanges: (_) async => const GitChanges(log: '', status: '', diff: ''),
  runTests:
      runTests ??
      (_) async => TestRunOutcome(passed: true, log: OutputLog.empty),
);
