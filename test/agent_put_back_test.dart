import 'dart:io';

import 'package:fide/models/build_failure.dart';
import 'package:fide/services/chat_model.dart';
import 'package:fide/services/code_edit_agent.dart';
import 'package:fide/services/project_file_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'disk_services.dart';
import 'fake_chat_model.dart';
import 'test_files.dart';

/// The keychain refusing the signing key, which no edit fixes.
const String _signing =
    'macos/Runner.xcodeproj: error: Command CodeSign failed\n'
    '** BUILD FAILED **';

/// The file a model edits for it all the same.
const String _project = 'macos/Runner.xcodeproj/project.pbxproj';

/// What the start of the reply says once the files are put back.
const String _putBack = 'The build still fails with the same errors';

void main() {
  final root = useTempDir('fide_put_back_');
  late List<String> steps;
  late List<String> reloaded;
  late int builds;

  setUp(() {
    steps = [];
    reloaded = [];
    builds = 0;
    writeFile(p.join(root().path, _project), 'SIGN = Automatic;\n');
  });

  File fileAt(String path) => File(p.join(root().path, path));

  /// The model's call replacing [from] with [to] in the Xcode project.
  Map<String, dynamic> editing(String from, String to) => toolCall(
    'replace_in_file',
    {'path': _project, 'old_text': from, 'new_text': to},
  );

  final check = toolCall('check_build', {'changes': 'x'});

  /// What Fix Build replies on [_signing] when the model sends [calls],
  /// then "Done.", each build failing with [failure]; [beforeBuild] runs as
  /// one starts.
  Future<String> fixBuild(
    List<Map<String, dynamic>> calls, {
    String failure = _signing,
    String notes = '',
    void Function()? beforeBuild,
  }) => CodeEditAgent(
    FakeChatModel(chatReplies: [...calls, answer('Done.')]),
    files: ProjectFileStore(
      root().path,
      reader: diskReader,
      searcher: diskSearch,
      walker: diskWalker,
    ),
    cancelToken: AiCancelToken(),
    hooks: CodeEditHooks(
      onStep: steps.add,
      onFileWritten: (path) async => reloaded.add(path),
      checkBuild: () async {
        beforeBuild?.call();
        builds++;
        return failure;
      },
      renameFile: (from, to) async {
        File(from).renameSync(to);
        return [to];
      },
    ),
  ).fixBuild(_signing, notes);

  test('puts back what the model changed or created when the same errors are '
      'left, saying so before what it claims', () async {
    final reply = await fixBuild([
      editing('Automatic', 'Manual'),
      toolCall('write_file', {
        'path': 'macos/new/Sign.xcconfig',
        'content': 'A',
      }),
      editing('Manual', 'None'),
      check,
    ]);

    expect(fileAt(_project).readAsStringSync(), 'SIGN = Automatic;\n');
    expect(fileAt('macos/new').existsSync(), isFalse);
    expect(reply, startsWith(_putBack));
    expect(reply, contains('`$_project`, `macos/new/Sign.xcconfig`'));
    expect(reply, endsWith('Done.'));
    // The editor shows them as they are again
    expect(reloaded.skip(3), [
      p.join(root().path, _project),
      p.join(root().path, 'macos/new/Sign.xcconfig'),
    ]);
    expect(builds, 1);
  });

  test('puts a file that is not UTF-8 back to the byte', () async {
    final legacy = fileAt('macos/old.strings')..writeAsBytesSync([0xff, 0xe9]);
    await fixBuild([
      toolCall('write_file', {'path': 'macos/old.strings', 'content': 'é'}),
      check,
    ]);
    expect(legacy.readAsBytesSync(), [0xff, 0xe9]);
  });

  test('checks again when the model edited after its last check, or never '
      'checked', () async {
    final reply = await fixBuild([check, editing('Automatic', 'Manual')]);
    expect(reply, startsWith(_putBack));
    expect(builds, 2);
    expect(steps.last, contains('check_build'));
  });

  test('keeps edits that changed the errors, or fixed them', () async {
    for (final failure in ['', 'macos/Podfile: error: No such pod']) {
      writeFile(fileAt(_project).path, 'SIGN = Automatic;\n');
      final reply = await fixBuild([
        editing('Automatic', 'Manual'),
        check,
      ], failure: failure);
      expect(reply, 'Done.', reason: failure);
      expect(fileAt(_project).readAsStringSync(), contains('Manual'));
    }
  });

  test('keeps edits the user asked for in the notes', () async {
    final reply = await fixBuild([
      editing('Automatic', 'Manual'),
      check,
    ], notes: 'Change the signing to manual');
    expect(reply, 'Done.');
    expect(fileAt(_project).readAsStringSync(), contains('Manual'));
  });

  test('keeps every edit once the user changed one of the files too', () async {
    final reply = await fixBuild([
      editing('Automatic', 'Manual'),
      check,
    ], beforeBuild: () => fileAt(_project).writeAsStringSync('MINE'));
    expect(reply, 'Done.');
    expect(fileAt(_project).readAsStringSync(), 'MINE');
  });

  test('keeps the edits made along with a change it can\'t put back', () async {
    writeFile(fileAt('macos/a.txt').path, 'a');
    final reply = await fixBuild([
      editing('Automatic', 'Manual'),
      toolCall('rename_file', {
        'path': 'macos/a.txt',
        'new_path': 'macos/b.txt',
      }),
      check,
    ]);
    expect(reply, 'Done.');
    expect(fileAt(_project).readAsStringSync(), contains('Manual'));
  });

  test('builds no more when the model edited nothing, or undid it', () async {
    expect(await fixBuild(const []), 'Done.');
    expect(
      await fixBuild([
        editing('Automatic', 'Manual'),
        editing('Manual', 'Automatic'),
      ]),
      'Done.',
    );
    expect(builds, 0);
  });

  test('a failure is the same whatever time it took, its order and how it is '
      'read, not with an error more or less', () {
    const raw =
        '/app/android/build.gradle: error: No SDK\n'
        '\n'
        '#0      throwToolExit (package:flutter_tools/src/base/common.dart:36:3)\n'
        'BUILD FAILED in 1m 4s\n';
    BuildFailure read(String errors) =>
        BuildFailure.read(errors, projectPath: '/app');

    final failure = read(raw);
    expect(failure.forModel, contains('android platform project'));
    for (final same in [
      failure.forModel,
      'BUILD FAILED in 850ms\nandroid/build.gradle: error: No SDK',
    ]) {
      expect(read(same).failsAs(failure), isTrue, reason: same);
    }
    for (final other in [
      'BUILD FAILED in 4s',
      '$raw\nandroid/app: error: No key',
      raw.replaceFirst('No SDK', 'No NDK'),
    ]) {
      expect(read(other).failsAs(failure), isFalse, reason: other);
    }
  });
}
