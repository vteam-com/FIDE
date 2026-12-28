import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/constants/constants.dart';
import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/readable_error.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:fide/services/git_runner.dart';
import 'package:path/path.dart' as p;

/// Changes a repository: creates it, stages, commits, discards, and
/// pushes and pulls its commits.
///
/// Each action returns nothing and throws a [GitException] with git's
/// stderr; the callers word what the user sees.
class GitWorkTree {
  /// Creates a work tree changing the repository through [_git] and
  /// deleting discarded untracked files with [entries].
  const GitWorkTree(this._git, {this._entries = const FileEntryService()});

  /// The index stage of a file without a merge conflict.
  static const String _mergedStage = '0';

  final GitRunner _git;
  final FileEntryService _entries;

  /// Rewrites the last commit with the staged changes; keeps its message
  /// when [message] is empty.
  ///
  /// Throws a [GitException] when a merge conflict remains or git fails.
  Future<void> amend(String path, String message) => _commit(path, [
    '--amend',
    ...message.isEmpty ? ['--no-edit'] : ['-m', message],
  ]);

  /// Creates a commit with [message].
  ///
  /// Throws a [GitException] when a merge conflict remains or git fails.
  Future<void> commit(String path, String message) =>
      _commit(path, ['-m', message]);

  /// Discards local changes for tracked [files] and removes untracked ones.
  ///
  /// Throws a [GitException] when git fails or can't run.
  Future<void> discard(String path, List<String> files) async {
    const command = '${DataKeys.git} ls-files';
    final untrackedFiles = <String>[];
    final modifiedFiles = <String>[];
    try {
      for (final file in files) {
        (await _git.isTracked(path, file) ? modifiedFiles : untrackedFiles).add(
          file,
        );
      }
    } on IOException catch (e) {
      throw GitException(command, ReadableError.describe(e));
    }

    if (modifiedFiles.isNotEmpty) {
      await _git.mutate(path, ['checkout', '--', ...modifiedFiles]);
    }

    for (final file in untrackedFiles) {
      final filePath = p.join(path, file);
      if (_entries.exists(filePath)) {
        await _entries.delete(filePath, isDirectory: false);
      }
    }
  }

  /// Initializes a new Git repository at [path].
  ///
  /// Throws a [GitException] when git fails.
  Future<void> init(String path) => _git.mutate(path, ['init']);

  /// Initializes a repository at [path] and commits everything in it; true
  /// only when init, add and commit all succeed within the Git timeout.
  Future<bool> initWithInitialCommit(String path) async {
    const steps = [
      ['init'],
      [DataKeys.add, '.'],
      [DataKeys.commit, '-m', 'Initial commit'],
    ];
    for (final args in steps) {
      final succeeded = await _git
          .succeeds(path, args)
          .timeout(AppDuration.gitOperationTimeout, onTimeout: () => false);
      if (!succeeded) return false;
    }
    return true;
  }

  /// Pulls remote changes into the current branch.
  ///
  /// Throws a [GitException] when git fails.
  Future<void> pull(String path) => _git.mutate(path, [DataKeys.pull]);

  /// Pushes local commits to the configured remote.
  ///
  /// Throws a [GitException] when git fails.
  Future<void> push(String path) => _git.mutate(path, ['push']);

  /// Stages [files].
  ///
  /// Throws a [GitException] when git fails.
  Future<void> stage(String path, List<String> files) =>
      _git.mutate(path, [DataKeys.add, ...files]);

  /// Stages [content] as the text of [file], its path from the repository
  /// folder [path], leaving the file on disk as it is: some of its changes
  /// staged, not all.
  ///
  /// Throws a [GitException] when the file isn't in the index, has a merge
  /// conflict, or git fails.
  Future<void> stageContent(String path, String file, String content) async {
    const list = ['ls-files', '--stage', '-z', '--'];
    final listed = await _git.checked(path, [...list, file]);
    // `<mode> <hash> <stage>\t<path>`, one per side of a conflict
    final entries = GitRunner.records('${listed.stdout}');
    final entry = entries.length == 1
        ? entries.first.split('\t').first.split(' ')
        : const [''];
    if (entry.last != _mergedStage) {
      throw GitException(
        '${DataKeys.git} ${list.join(' ')} $file',
        GitStrings.notStagedByChange,
      );
    }
    final hash = await _git.outputWithInput(path, [
      'hash-object',
      '-w',
      '--stdin',
      '--path',
      file,
    ], content);
    await _git.mutate(path, [
      'update-index',
      '--cacheinfo',
      '${entry.first},$hash,$file',
    ]);
  }

  /// Unstages [files] from the index.
  ///
  /// Throws a [GitException] when git fails.
  Future<void> unstage(String path, List<String> files) =>
      _git.mutate(path, ['reset', DataKeys.head, ...files]);

  /// Runs `git commit` with [args] in [path], refusing while a merge
  /// conflict remains, so no path commits one unresolved.
  ///
  /// Throws a [GitException] when a conflict remains or git fails.
  Future<void> _commit(String path, List<String> args) async {
    final command = [DataKeys.commit, ...args];
    final unmerged = await _git.checked(path, [
      DataKeys.diff,
      '--name-only',
      '--diff-filter=U',
    ]);
    if (unmerged.stdout.toString().trim().isNotEmpty) {
      throw GitException(
        '${DataKeys.git} ${command.join(' ')}',
        GitStrings.resolveConflictsBeforeCommit,
      );
    }
    await _git.mutate(path, command);
  }
}
