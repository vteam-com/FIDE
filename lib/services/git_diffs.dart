import 'dart:io';
import 'dart:typed_data';

import 'package:fide/constants/data_keys.dart';
import 'package:fide/models/file_extension.dart';
import 'package:fide/models/git_changes.dart';
import 'package:fide/services/file_content_reader.dart';
import 'package:fide/services/file_entry_service.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/git_status_reader.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

/// Reads what changed in a repository as text: unified diffs, and a
/// file's committed content beside its working copy.
class GitDiffs {
  /// Creates a diff reader running git through [_git], following moves
  /// with [status], by default a reader of its own, and reading the
  /// working copy with [_reader] and [_entries].
  GitDiffs(
    this._git, {
    GitStatusReader? status,
    this._reader = const FileContentReader(),
    this._entries = const FileEntryService(),
  }) : _status = status ?? GitStatusReader(_git, entries: _entries);

  static final Logger _logger = Logger('GitDiffs');

  final GitRunner _git;
  final GitStatusReader _status;
  final FileContentReader _reader;
  final FileEntryService _entries;

  /// What changed under [path] (a file or folder, relative to the
  /// repository folder [root], `.` for all): its last [commits] touching
  /// it, the files changed since the last commit, and their diff against
  /// it.
  Future<GitChanges> changesUnder(
    String root,
    String path, {
    required int commits,
  }) async {
    Future<String> git(List<String> args) async =>
        (await _git.outputOf(root, args))?.trimRight() ?? '';
    return GitChanges(
      log: await git([
        DataKeys.log,
        '-$commits',
        '--date=relative',
        '--format=%h %ad %s',
        '--',
        path,
      ]),
      status: await git([
        'status',
        '--short',
        '--untracked-files=all',
        '--',
        path,
      ]),
      diff: await git([DataKeys.diff, DataKeys.head, '-M', '--', path]),
    );
  }

  /// The absolute paths of the Dart files under the folder [root] changed
  /// since the last commit, staged or not, new ones aside; none when it is
  /// in no repository or git can't run.
  Future<List<String>> changedDartFiles(String root) async => [
    for (final path in GitRunner.records(
      await _git.outputOf(root, [
        DataKeys.diff,
        DataKeys.head,
        '--name-only',
        '--relative',
        '--diff-filter=d',
        '-z',
        '--',
        '*.${FileExtension.dart}',
      ]),
    ))
      p.join(root, path),
  ];

  /// The two sides of the change to the absolute [filePath] since HEAD:
  /// its committed content (empty when it isn't in HEAD) and [newText], or
  /// without it the working copy. Null when the file isn't in a Git
  /// repository.
  Future<({String oldText, String newText})?> diffAgainstHead(
    String filePath, {
    String? newText,
  }) async {
    if (!await _status.isRepository(p.dirname(filePath))) return null;
    return (
      oldText: await headContent(filePath),
      newText: newText ?? await _readWorkingCopy(filePath),
    );
  }

  /// The raw bytes of the absolute [filePath] at HEAD, or of the file it
  /// moved from, as [headContent] reads them; null when it isn't there:
  /// for binary files such as images, which [headContent] would mangle.
  Future<Uint8List?> headBytes(String filePath) =>
      _showAtHead(filePath, _git.bytesOf);

  /// The committed content of the absolute [filePath] at HEAD, or for a
  /// file moved since, staged or not, that of the file it moved from; an
  /// empty string when it isn't in HEAD (new or untracked).
  Future<String> headContent(String filePath) async =>
      await _showAtHead(filePath, _git.outputOf) ?? '';

  /// The staged content of the absolute [filePath], that of its last
  /// commit while nothing of it is staged; null when it isn't in the
  /// index, as an untracked file, or has a merge conflict.
  Future<String?> stagedContent(String filePath) => _git.outputOf(
    p.dirname(filePath),
    [DataKeys.show, ':./${p.basename(filePath)}'],
  );

  /// A summary of the staged changes followed by their unified diff, a
  /// moved file shown as renamed, so a cut diff still names every staged
  /// file; empty when nothing is staged.
  ///
  /// Throws a [GitException] when git fails.
  Future<String> stagedDiff(String path) async {
    final output = StringBuffer();
    for (final args in [
      [DataKeys.diff, '--cached', '-M', '--stat'],
      [DataKeys.diff, '--cached', '-M'],
    ]) {
      final result = await _git.checked(path, args);
      output.writeln(result.stdout.toString().trim());
    }
    return output.toString().trim();
  }

  /// The working-copy content of [filePath], or '' when it is missing or
  /// unreadable.
  Future<String> _readWorkingCopy(String filePath) async {
    if (!_entries.exists(filePath)) return '';
    try {
      return await _reader.read(filePath);
    } on FileSystemException catch (e) {
      _logger.warning('Working copy of $filePath unreadable: $e');
      return '';
    }
  }

  /// What [show] collects of `git show` of the absolute [filePath] at
  /// HEAD, run from the file's own directory so the path resolves wherever
  /// the repository root is; when the file isn't in HEAD, of the file it
  /// moved from, run from the root. Null when neither is there.
  Future<T?> _showAtHead<T>(
    String filePath,
    Future<T?> Function(String directory, List<String> args) show,
  ) async {
    final own = await show(p.dirname(filePath), [
      DataKeys.show,
      '${DataKeys.head}:./${p.basename(filePath)}',
    ]);
    if (own != null) return own;
    final location = await _status.repoLocation(p.dirname(filePath));
    if (location == null) return null;
    final String? headPath;
    try {
      headPath = (await _status.status(location.root))
          .headPathOf(location.pathOf(p.basename(filePath)));
    } on GitException catch (e) {
      // Without the status, no move is followed: the file reads as new
      _logger.fine('No status to follow $filePath to HEAD: $e');
      return null;
    }
    if (headPath == null) return null;
    return show(location.root, [DataKeys.show, '${DataKeys.head}:$headPath']);
  }
}
