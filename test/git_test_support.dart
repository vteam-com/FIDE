import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Runs the real git with [args] in [dir] and returns its output, failing
/// the test when it exits with an error.
String git(String dir, List<String> args) {
  final result = Process.runSync('git', args, workingDirectory: dir);
  if (result.exitCode != 0) {
    fail('git ${args.join(' ')} failed: ${result.stderr}');
  }
  return result.stdout.toString();
}

/// Names the committer of the repository at [dir], so commits there need
/// no global git identity.
void setGitIdentity(String dir) {
  git(dir, ['config', 'user.email', 'test@example.com']);
  git(dir, ['config', 'user.name', 'Test']);
}

/// Makes [dir] a new git repository with a committer named.
void initGitRepo(String dir) {
  git(dir, ['init', '-q']);
  setGitIdentity(dir);
}

/// Stages everything in the repository at [dir] and commits it as
/// [message].
void commitAll(String dir, {String message = 'init'}) {
  git(dir, ['add', '.']);
  git(dir, ['commit', '-q', '-m', message]);
}
