import 'dart:io';

import 'package:fide/models/build_failure.dart';
import 'package:fide/models/flutter_platform.dart';
import 'package:fide/services/build_fixer.dart';
import 'package:fide/services/desktop_shell.dart';
import 'package:fide/services/flutter_build_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'fake_process_runner.dart';
import 'test_files.dart';

void main() {
  final project = useTempDir('build_fixer');

  /// Runs the fix of [cause] on [platform] with a runner exiting with
  /// [exitCode]; returns the runner, the exit code and the error lines.
  Future<(ScriptedProcessRunner, int, List<String>)> fix(
    BuildFailureCause cause,
    FlutterPlatform platform, {
    int exitCode = 0,
    String stderr = '',
  }) async {
    final runner = ScriptedProcessRunner(exitCode: exitCode, stderr: stderr);
    final errors = <String>[];
    final code = await BuildFixer(runner, MacDesktopShell(runner)).fix(
      project().path,
      cause,
      platform,
      BuildOutput(onOutput: (_) {}, onError: errors.add),
    );
    return (runner, code, errors);
  }

  test('renews the signing building as Flutter does, allowing it', () async {
    final macos = p.join(project().path, 'macos');
    Directory(p.join(macos, 'Runner.xcworkspace')).createSync(recursive: true);

    final (runner, _, _) = await fix(
      BuildFailureCause.signingProfileOutdated,
      FlutterPlatform.macos,
    );

    final (line, folder) = runner.ran.single;
    final build = p.join(project().path, 'build', 'macos');
    expect(folder, macos);
    expect(runner.runs.single, [
      'xcodebuild',
      '-workspace',
      p.join(macos, 'Runner.xcworkspace'),
      '-scheme',
      'Runner',
      '-configuration',
      'Debug',
      '-derivedDataPath',
      build,
      '-destination',
      'platform=macOS',
      'OBJROOT=${p.join(build, 'Build', 'Intermediates.noindex')}',
      'SYMROOT=${p.join(build, 'Build', 'Products')}',
      'COMPILER_INDEX_STORE_ENABLE=NO',
      '-quiet',
      '-allowProvisioningUpdates',
      'build',
    ]);
    expect(line, contains('-allowProvisioningUpdates'));
  });

  test('opens the Xcode project when the folder has no workspace', () async {
    final (runner, _, _) = await fix(
      BuildFailureCause.xcodeAccountMissing,
      FlutterPlatform.ios,
    );

    expect(runner.runs.single, [
      'open',
      p.join(project().path, 'ios', 'Runner.xcodeproj'),
    ]);
  });

  test('installs the pods updating their specs, telling a failure', () async {
    final (runner, exitCode, errors) = await fix(
      BuildFailureCause.podSpecsOutdated,
      FlutterPlatform.ios,
      exitCode: 1,
      stderr: 'pod: no network',
    );

    expect(runner.ran.single, (
      'pod install --repo-update',
      p.join(project().path, 'ios'),
    ));
    expect(exitCode, 1);
    expect(errors, ['pod: no network']);
  });
}
