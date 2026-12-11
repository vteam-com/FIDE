import 'dart:io';

import 'package:fide/models/git_file_status.dart';
import 'package:fide/providers/git_diff_stats_provider.dart';
import 'package:fide/providers/git_file_status_provider.dart';
import 'package:fide/providers/git_repo_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

// Runs git in [dir], failing the test on a non-zero exit
void _git(String dir, List<String> args) {
  final result = Process.runSync('git', args, workingDirectory: dir);
  if (result.exitCode != 0) {
    fail('git ${args.join(' ')} failed: ${result.stderr}');
  }
}

void main() {
  late Directory repo;
  late ProviderContainer container;

  setUp(() {
    repo = Directory.systemTemp.createTempSync('fide_git_status_');
    _git(repo.path, ['init', '-q']);
    _git(repo.path, ['config', 'user.email', 'test@example.com']);
    _git(repo.path, ['config', 'user.name', 'Test']);
    container = ProviderContainer();
  });

  tearDown(() {
    container.dispose();
    repo.deleteSync(recursive: true);
  });

  /// The status of [file] in the project at [project], once its
  /// repository and location are read.
  Future<GitFileStatus> statusOf(String project, String file) async {
    container.listen(gitRepoControllerProvider(project), (_, _) {});
    container.listen(gitRepoLocationProvider(project), (_, _) {});
    final provider = gitFileStatusProvider((projectPath: project, path: file));
    container.listen(provider, (_, _) {});
    await container.read(gitRepoControllerProvider(project).future);
    await container.read(gitRepoLocationProvider(project).future);
    return container.read(provider);
  }

  test('finds a changed file of a project at the repository root', () async {
    final file = path.join(repo.path, 'lib', 'main.dart');
    File(file)
      ..createSync(recursive: true)
      ..writeAsStringSync('one\n');
    _git(repo.path, ['add', '.']);
    _git(repo.path, ['commit', '-q', '-m', 'init']);
    File(file).writeAsStringSync('two\n');

    expect(await statusOf(repo.path, file), isNot(GitFileStatus.clean));
  });

  test('finds a changed file of a project below the repository root, '
      'as in a monorepo', () async {
    final project = path.join(repo.path, 'apps', 'mobile');
    final file = path.join(project, 'lib', 'main.dart');
    File(file)
      ..createSync(recursive: true)
      ..writeAsStringSync('one\n');
    _git(repo.path, ['add', '.']);
    _git(repo.path, ['commit', '-q', '-m', 'init']);
    File(file).writeAsStringSync('two\n');

    expect(await statusOf(project, file), isNot(GitFileStatus.clean));
  });
}
