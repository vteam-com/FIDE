import 'package:fide/providers/git_repo_controller.dart';
import 'package:fide/providers/project_lifecycle_providers.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/providers/staged_changes_provider.dart';
import 'package:fide/services/line_diff.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';

import 'git_test_support.dart';
import 'notifier_container.dart';
import 'test_files.dart';

void main() {
  test('a change staged through the repository is read as staged, the file '
      'in the project of a monorepo', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const committed = 'a\nb\nc\n';
    const modified = 'A\nb\nC\n';
    final repo = tempDir('fide_staged_').path;
    final project = '$repo/app';
    final file = '$project/a.txt';
    initGitRepo(repo);
    writeFile(file, committed);
    commitAll(repo);
    writeFile(file, modified);
    final container = testContainer(
      overrides: [
        currentProjectPathProvider.overrideWithValue(project),
        processRunnerProvider.overrideWithValue(const ProcessRunner()),
      ],
    );
    final staged = stagedChangesProvider((
      filePath: file,
      committed: committed,
      modified: modified,
    ));
    container.listen(staged, (_, _) {});
    final rows = LineDiff.computeLines(committed, modified);
    final [first, last] = LineDiff.changeStarts(rows);

    await container.read(gitRepoControllerProvider(project).future);
    final before = (await container.read(staged.future))!;
    expect(before.isStaged(rows, last), isFalse);
    await container
        .read(gitRepoControllerProvider(project).notifier)
        .stageContent(file, before.staging(rows, last));

    final after = (await container.read(staged.future))!;
    expect(after.isStaged(rows, last), isTrue);
    expect(after.isStaged(rows, first), isFalse);
    expect(git(repo, ['show', ':app/a.txt']), 'a\nb\nC\n');
  });
}
