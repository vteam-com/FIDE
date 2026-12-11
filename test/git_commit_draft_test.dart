import 'package:fide/models/git_status.dart';
import 'package:fide/providers/git_commit_draft_controller.dart';
import 'package:fide/providers/service_providers.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/git_work_tree.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_git.dart';
import 'open_project_helper.dart';

/// A work tree whose commits fail, as git does when a pre-commit hook
/// rejects one, or succeed when [fails] is false.
class _WorkTree extends GitWorkTree {
  /// Creates a work tree committing, or failing to when [fails].
  _WorkTree({required this.fails}) : super(const GitRunner(ProcessRunner()));

  /// Whether each commit fails.
  final bool fails;

  /// The messages committed.
  final List<String> committed = [];

  @override
  Future<void> commit(String path, String message) async {
    if (fails) throw const GitException('git commit', 'pre-commit hook failed');
    committed.add(message);
  }
}

void main() {
  /// A container whose project `/repo` commits through [workTree].
  ProviderContainer containerWith(_WorkTree workTree) {
    final container = ProviderContainer(
      overrides: [
        ...fakeGitOverrides(
          () => GitStatus(staged: ['a.txt'], unstaged: [], untracked: []),
        ),
        gitWorkTreeProvider.overrideWithValue(workTree),
      ],
    );
    addTearDown(container.dispose);
    openProjectAt(container, '/repo');
    return container;
  }

  test('a failed commit keeps the message typed', () async {
    final container = containerWith(_WorkTree(fails: true));
    final draft = gitCommitDraftProvider('/repo');
    container.listen(draft, (_, _) {});
    container.read(draft.notifier).edit('Git: a long message');

    await expectLater(
      container.read(draft.notifier).commit(),
      throwsA(isA<GitException>()),
    );

    expect(container.read(draft).message, 'Git: a long message');
    expect(container.read(draft).isCommitting, isFalse);
  });

  test('a commit that succeeds clears the message', () async {
    final workTree = _WorkTree(fails: false);
    final container = containerWith(workTree);
    final draft = gitCommitDraftProvider('/repo');
    container.listen(draft, (_, _) {});
    container.read(draft.notifier).edit('Git: done');

    await container.read(draft.notifier).commit();

    expect(workTree.committed, ['Git: done']);
    expect(container.read(draft).message, isEmpty);
    expect(container.read(draft).isCommitting, isFalse);
  });
}
