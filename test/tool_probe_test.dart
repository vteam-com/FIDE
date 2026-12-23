import 'dart:io';

import 'package:fide/services/flutter_sdk.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/git_work_tree.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_process_runner.dart';
import 'test_files.dart';

/// A runner whose tool is missing: every command throws as if its
/// executable were not found.
ScriptedProcessRunner _missingTool() => ScriptedProcessRunner(
  error: const ProcessException('tool', [], 'No such file'),
);

void main() {
  group('ProcessRunner probes', () {
    test('outputOf returns stdout only on success', () async {
      expect(
        await ScriptedProcessRunner(stdout: 'ok').outputOf('tool', []),
        'ok',
      );
      expect(
        await ScriptedProcessRunner(exitCode: 1).outputOf('tool', []),
        null,
      );
      expect(await _missingTool().outputOf('tool', []), null);
    });

    test('succeeds is false when the tool is missing', () async {
      expect(await ScriptedProcessRunner().succeeds('tool', []), true);
      expect(await _missingTool().succeeds('tool', []), false);
    });
  });

  test('FlutterSdk parses Flutter and Dart versions', () async {
    const output =
        'Flutter 3.24.0 • channel stable\nTools • Dart 3.5.0 • DevTools 2.37.2';

    final versions = await FlutterSdk(ScriptedProcessRunner(stdout: output))
        .versions();

    expect(versions?.flutter, '3.24.0');
    expect(versions?.dart, '3.5.0');
    expect(await FlutterSdk(_missingTool()).versions(), isNull);
  });

  test('FlutterSdk finds the bundled Dart SDK', () async {
    const output = '{"flutterRoot": "/sdk/flutter", "frameworkVersion": "3"}';

    expect(
      await FlutterSdk(ScriptedProcessRunner(stdout: output)).dartSdkPath(),
      p.join('/sdk/flutter', 'bin', 'cache', 'dart-sdk'),
    );
    expect(
      await FlutterSdk(ScriptedProcessRunner(stdout: 'oops')).dartSdkPath(),
      isNull,
    );
  });

  test('GitRunner.version distinguishes missing from unparseable', () async {
    expect(
      await GitRunner(
        ScriptedProcessRunner(stdout: 'git version 2.39.3 (Apple Git-145)'),
      ).version(),
      '2.39.3',
    );
    expect(
      await GitRunner(ScriptedProcessRunner(stdout: 'weird')).version(),
      'Unknown',
    );
    expect(await GitRunner(_missingTool()).version(), isNull);
  });

  test('discard never deletes files when git cannot run', () async {
    final repo = tempDir('fide_discard_');
    final file = File('${repo.path}/keep.dart')..writeAsStringSync('x');

    await expectLater(
      GitWorkTree(GitRunner(_missingTool())).discard(repo.path, ['keep.dart']),
      throwsA(isA<GitException>()),
    );
    expect(file.existsSync(), true);
  });
}
