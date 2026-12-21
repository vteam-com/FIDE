import 'dart:io';

import 'package:fide/services/executable_path.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_files.dart';

void main() {
  final tempDir = useTempDir('fide_executable_path');

  /// Writes an executable script named `fide-tool` printing `found` in a
  /// `bin` folder of the temporary folder; returns that folder.
  String writeTool() {
    final bin = '${tempDir().path}/bin';
    final tool = writeFile('$bin/fide-tool', '#!/bin/sh\necho found\n');
    Process.runSync('chmod', ['+x', tool.path]);
    return bin;
  }

  group('ExecutablePath.resolve', () {
    test('finds a bare name in the first folder of PATH holding it', () {
      final bin = writeTool();

      expect(
        ExecutablePath.resolve('fide-tool', {
          ExecutablePath.pathKey: '/nowhere:$bin',
        }),
        '$bin/fide-tool',
      );
    });

    test('leaves the name as is without a PATH or a folder holding it', () {
      expect(ExecutablePath.resolve('fide-tool', const {}), 'fide-tool');
      expect(
        ExecutablePath.resolve('fide-tool', {
          ExecutablePath.pathKey: tempDir().path,
        }),
        'fide-tool',
      );
    });

    test('leaves a path as is', () {
      expect(
        ExecutablePath.resolve('/bin/sh', {ExecutablePath.pathKey: '/x'}),
        '/bin/sh',
      );
    });
  }, skip: Platform.isWindows ? 'FIDE sets no PATH on Windows' : null);

  test(
    'ProcessRunner starts a command found only on the PATH it sets',
    () async {
      final bin = writeTool();
      final runner = ProcessRunner.withEnvironment(
        () async => {ExecutablePath.pathKey: '$bin:/usr/bin:/bin'},
      );

      final process = await runner.start('fide-tool', const []);
      final result = await runner.run('fide-tool', const []);

      expect(await process.exitCode, 0);
      expect('${result.stdout}'.trim(), 'found');
    },
    skip: Platform.isWindows ? 'FIDE sets no PATH on Windows' : null,
  );
}
