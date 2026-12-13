import 'dart:convert';
import 'dart:io';

import 'package:fide/constants/app_strings.dart';
import 'package:fide/models/file_system_item.dart';
import 'package:fide/models/git_diff_stats.dart';
import 'package:fide/models/git_file_status.dart';
import 'package:fide/models/git_sync_counts.dart';
import 'package:fide/services/agent_reports.dart';
import 'package:fide/services/git_diff_stats_reader.dart';
import 'package:fide/services/git_diffs.dart';
import 'package:fide/services/git_history.dart';
import 'package:fide/services/git_runner.dart';
import 'package:fide/services/git_status_reader.dart';
import 'package:fide/services/git_work_tree.dart';
import 'package:fide/services/process_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

// Runs git in [dir], failing the test on a non-zero exit
void _git(String dir, List<String> args) {
  final result = Process.runSync('git', args, workingDirectory: dir);
  if (result.exitCode != 0) {
    fail('git ${args.join(' ')} failed: ${result.stderr}');
  }
}

/// Runs the real git.
const GitRunner _runner = GitRunner(ProcessRunner());

void main() {
  final statusReader = GitStatusReader(_runner);
  const history = GitHistory(_runner);
  final diffs = GitDiffs(_runner);
  final counter = GitDiffStatsReader(_runner);
  const workTree = GitWorkTree(_runner);
  late Directory repo;

  /// Line counts of the absolute [filePath] against HEAD, read as the
  /// editor's tabs read them; null outside a repository.
  Future<GitDiffStats?> fileDiffStats(String filePath) async {
    final location = await statusReader.repoLocation(path.dirname(filePath));
    if (location == null) return null;
    return counter.diffStatsIn(
      await counter.headChanges(location.root),
      location,
      filePath,
    );
  }

  late String nestedFile;

  setUp(() {
    repo = Directory.systemTemp.createTempSync('fide_git_');
    _git(repo.path, ['init', '-q']);
    _git(repo.path, ['config', 'user.email', 'test@example.com']);
    _git(repo.path, ['config', 'user.name', 'Test']);

    // A file below the repo root catches repo-relative path mistakes
    Directory(path.join(repo.path, 'lib')).createSync();
    nestedFile = path.join(repo.path, 'lib', 'main.dart');
    File(nestedFile).writeAsStringSync('committed\n');
    _git(repo.path, ['add', '.']);
    _git(repo.path, ['commit', '-q', '-m', 'init']);
  });

  tearDown(() => repo.deleteSync(recursive: true));

  test('headContent reads a nested file by absolute path', () async {
    File(nestedFile).writeAsStringSync('edited\n');

    expect(await diffs.headContent(nestedFile), 'committed\n');
  });

  test('headContent is empty for files not in HEAD', () async {
    final newFile = path.join(repo.path, 'lib', 'new.dart');
    File(newFile).writeAsStringSync('new\n');

    expect(await diffs.headContent(newFile), '');
  });

  test('headBytes reads binary content from HEAD', () async {
    final image = path.join(repo.path, 'lib', 'pixel.bin');
    File(image).writeAsBytesSync([0, 255, 10, 0, 13, 0]);
    _git(repo.path, ['add', '.']);
    _git(repo.path, ['commit', '-q', '-m', 'binary']);
    File(image).writeAsBytesSync([1, 2]);
    _git(repo.path, ['add', '.']);
    File(image).writeAsBytesSync([3]);

    expect(await diffs.headBytes(image), [0, 255, 10, 0, 13, 0]);
    expect(await diffs.headBytes(path.join(repo.path, 'missing.bin')), isNull);
  });

  test('a changed binary file has changes without line counts', () async {
    final image = path.join(repo.path, 'lib', 'pixel.bin');
    File(image).writeAsBytesSync([0, 255, 10, 0, 13, 0]);
    _git(repo.path, ['add', '.']);
    _git(repo.path, ['commit', '-q', '-m', 'binary']);
    File(image).writeAsBytesSync([0, 255, 10, 0, 13, 1]);

    final stats = await fileDiffStats(image);

    expect(stats!.isBinary, isTrue);
    expect(stats.hasChanges, isTrue);
    expect((stats.added, stats.removed), (0, 0));
  });

  test('a failing mutation throws GitException', () async {
    expect(
      workTree.commit(repo.path, 'nothing to commit'),
      throwsA(isA<GitException>()),
    );
  });

  group('a merge conflict', () {
    setUp(() {
      // Two branches edit the same line, so merging them conflicts
      _git(repo.path, ['checkout', '-q', '-b', 'other']);
      File(nestedFile).writeAsStringSync('theirs\n');
      _git(repo.path, ['commit', '-qam', 'theirs']);
      _git(repo.path, ['checkout', '-q', '-']);
      File(nestedFile).writeAsStringSync('ours\n');
      _git(repo.path, ['commit', '-qam', 'ours']);
      final merge = Process.runSync('git', [
        'merge',
        'other',
      ], workingDirectory: repo.path);
      expect(merge.exitCode, isNot(0));
    });

    test('is listed once, as updated', () async {
      final status = await statusReader.status(repo.path);

      expect(status.conflicted, ['lib/main.dart']);
      expect(status.staged, isEmpty);
      expect(status.unstaged, isEmpty);
      expect(status.statusOf('lib/main.dart'), GitFileStatus.updated);
    });

    test('refuses a commit until staged, which resolves it', () async {
      await expectLater(
        workTree.commit(repo.path, 'merge'),
        throwsA(
          isA<GitException>().having(
            (e) => e.details,
            'details',
            AppStrings.resolveConflictsBeforeCommit,
          ),
        ),
      );
      await workTree.stage(repo.path, ['lib/main.dart']);
      expect((await statusReader.status(repo.path)).hasConflicts, isFalse);
      await workTree.commit(repo.path, 'merge');
    });
  });

  test('canAmend is true for an unpushed commit', () async {
    expect(await history.canAmend(repo.path), isTrue);
  });

  test('canAmend is false once the commit is on a remote branch', () async {
    final remote = Directory.systemTemp.createTempSync('fide_git_remote_');
    addTearDown(() => remote.deleteSync(recursive: true));
    _git(remote.path, ['init', '-q', '--bare']);
    _git(repo.path, ['remote', 'add', 'origin', remote.path]);
    _git(repo.path, ['push', '-q', 'origin', 'HEAD']);

    expect(await history.canAmend(repo.path), isFalse);
  });

  test('amend with an empty message keeps the last commit message', () async {
    File(nestedFile).writeAsStringSync('amended\n');
    _git(repo.path, ['add', 'lib/main.dart']);

    await workTree.amend(repo.path, '');

    final commits = await history.recentCommits(repo.path);
    expect(commits.map((c) => c.message), ['init']);
    expect(await diffs.headContent(nestedFile), 'amended\n');
  });

  test('amend with a message rewords the last commit', () async {
    await workTree.amend(repo.path, 'reworded');

    final commits = await history.recentCommits(repo.path);
    expect(commits.map((c) => c.message), ['reworded']);
  });

  test('staged diff names staged files and leaves out unstaged ones', () async {
    File(nestedFile).writeAsStringSync('staged\n');
    _git(repo.path, ['add', '.']);
    File(path.join(repo.path, 'other.txt')).writeAsStringSync('unstaged\n');

    final diff = await diffs.stagedDiff(repo.path);

    expect(diff, contains('lib/main.dart'));
    expect(diff, contains('+staged'));
    expect(diff, isNot(contains('other.txt')));
  });

  test('changes under a path tell its commits, files and diff', () async {
    File(nestedFile).writeAsStringSync('edited\n');
    File(path.join(repo.path, 'lib', 'new.dart')).writeAsStringSync('new\n');
    File(path.join(repo.path, 'other.txt')).writeAsStringSync('elsewhere\n');

    final found = await diffs.changesUnder(repo.path, 'lib', commits: 5);
    final changes = AgentReports.gitChanges(found);

    expect(found.status.split('\n'), [' M lib/main.dart', '?? lib/new.dart']);
    expect(changes, startsWith('Last commits:\n'));
    expect(changes, contains(' init'));
    expect(changes, contains(' M lib/main.dart'));
    expect(changes, contains('?? lib/new.dart'));
    expect(changes, contains('-committed\n+edited'));
    expect(changes, isNot(contains('other.txt')));
  });

  test('changes under a clean path say nothing changed', () async {
    final changes = AgentReports.gitChanges(
      await diffs.changesUnder(repo.path, '.', commits: 5),
    );

    expect(changes, contains('Nothing changed since the last commit.'));
    expect(changes, isNot(contains('Diff')));
  });

  test('staged diff shows a moved file as renamed', () async {
    _git(repo.path, ['mv', 'lib/main.dart', 'lib/app.dart']);

    final diff = await diffs.stagedDiff(repo.path);

    expect(diff, contains('rename from lib/main.dart'));
    expect(diff, isNot(contains('-committed')));
  });

  test(
    'syncCounts reports commits to push and, after a fetch, to pull',
    () async {
      expect(await history.syncCounts(repo.path), GitSyncCounts.none);

      final remote = Directory.systemTemp.createTempSync('fide_git_remote_');
      final other = Directory.systemTemp.createTempSync('fide_git_other_');
      addTearDown(() {
        remote.deleteSync(recursive: true);
        other.deleteSync(recursive: true);
      });
      _git(remote.path, ['init', '-q', '--bare']);
      _git(repo.path, ['remote', 'add', 'origin', remote.path]);
      _git(repo.path, ['push', '-q', '-u', 'origin', 'HEAD']);

      File(nestedFile).writeAsStringSync('local\n');
      _git(repo.path, ['commit', '-qam', 'local']);
      expect(
        await history.syncCounts(repo.path),
        const GitSyncCounts(ahead: 1, behind: 0),
      );

      // Another clone pushes a commit this repo hasn't fetched yet
      _git(other.path, ['clone', '-q', remote.path, '.']);
      _git(other.path, ['config', 'user.email', 'test@example.com']);
      _git(other.path, ['config', 'user.name', 'Test']);
      File(path.join(other.path, 'remote.txt')).writeAsStringSync('remote\n');
      _git(other.path, ['add', '.']);
      _git(other.path, ['commit', '-qm', 'remote']);
      _git(other.path, ['push', '-q']);

      expect(await history.fetch(repo.path), isTrue);
      expect(
        await history.syncCounts(repo.path),
        const GitSyncCounts(ahead: 1, behind: 1),
      );
    },
  );

  test('status tells added, modified and deleted files apart', () async {
    File(path.join(repo.path, 'added.txt')).writeAsStringSync('a\n');
    File(path.join(repo.path, 'gone.txt')).writeAsStringSync('g\n');
    _git(repo.path, ['add', '.']);
    _git(repo.path, ['commit', '-q', '-m', 'more']);
    File(path.join(repo.path, 'new.txt')).writeAsStringSync('n\n');
    _git(repo.path, ['add', 'new.txt']);
    File(path.join(repo.path, 'gone.txt')).deleteSync();
    File(nestedFile).writeAsStringSync('edited\n');

    final status = await statusReader.status(repo.path);

    expect(status.stagedKinds, {'new.txt': GitFileStatus.added});
    expect(status.unstagedKinds, {
      'gone.txt': GitFileStatus.deleted,
      'lib/main.dart': GitFileStatus.modified,
    });
    expect(status.statusOf('new.txt'), GitFileStatus.added);
    expect(status.statusOf('lib/main.dart'), GitFileStatus.modified);
  });

  test('changeStats counts lines per staged and unstaged file', () async {
    File(nestedFile).writeAsStringSync('one\ntwo\n');
    _git(repo.path, ['add', '.']);
    File(path.join(repo.path, 'new.txt')).writeAsStringSync('x\ny\nz');

    final stats = await counter.changeStats(
      repo.path,
      await statusReader.status(repo.path),
    );

    final staged = stats.staged['lib/main.dart']!;
    expect((staged.added, staged.removed), (2, 1));
    expect(stats.unstaged['new.txt']!.added, 3);
  });

  test('changeStats counts an untracked binary file as zero lines', () async {
    // Not valid UTF-8, like the bytes of a PNG
    File(path.join(repo.path, 'image.png')).writeAsBytesSync([0x89, 0xff]);

    final stats = await counter.changeStats(
      repo.path,
      await statusReader.status(repo.path),
    );

    expect(stats.unstaged['image.png']!.added, 0);
  });

  test('recentCommits dates commits and flags unpushed ones', () async {
    final remote = Directory.systemTemp.createTempSync('fide_git_remote_');
    addTearDown(() => remote.deleteSync(recursive: true));
    _git(remote.path, ['init', '-q', '--bare']);
    _git(repo.path, ['remote', 'add', 'origin', remote.path]);
    _git(repo.path, ['push', '-q', '-u', 'origin', 'HEAD']);
    File(nestedFile).writeAsStringSync('local\n');
    _git(repo.path, ['commit', '-q', '-am', 'local only']);

    final commits = await history.recentCommits(repo.path);

    expect(commits.map((c) => (c.message, c.isUnpushed)), [
      ('local only', true),
      ('init', false),
    ]);
    expect(
      DateTime.now().difference(commits.first.date),
      lessThan(const Duration(minutes: 1)),
    );
  });

  test('diffStatsIn counts staged and unstaged edits against HEAD', () async {
    File(nestedFile).writeAsStringSync('staged\n');
    _git(repo.path, ['add', 'lib/main.dart']);
    File(nestedFile).writeAsStringSync('staged\nworking\n');

    final stats = await fileDiffStats(nestedFile);

    expect((stats!.added, stats.removed, stats.isNewFile), (2, 1, false));
  });

  test('diffStatsIn is zero for an unchanged file', () async {
    final stats = await fileDiffStats(nestedFile);

    expect(stats!.hasChanges, isFalse);
  });

  test('diffStatsIn counts untracked and ignored files as new', () async {
    File(path.join(repo.path, '.gitignore')).writeAsStringSync('out/\n');
    final fresh = path.join(repo.path, 'lib', 'feature', 'new.dart');
    final ignored = path.join(repo.path, 'out', 'gen.dart');
    for (final file in [fresh, ignored]) {
      File(file)
        ..createSync(recursive: true)
        ..writeAsStringSync('a\nb');
    }

    for (final file in [fresh, ignored]) {
      final stats = await fileDiffStats(file);
      expect((stats!.added, stats.isNewFile), (2, true), reason: file);
    }
  });

  test('diffStatsIn counts a staged file before the first commit', () {
    final fresh = Directory.systemTemp.createTempSync('fide_git_fresh_');
    addTearDown(() => fresh.deleteSync(recursive: true));
    _git(fresh.path, ['init', '-q']);
    final file = path.join(fresh.path, 'a.txt');
    File(file).writeAsStringSync('one\ntwo\n');
    _git(fresh.path, ['add', '.']);

    expect(
      fileDiffStats(file),
      completion(
        isA<GitDiffStats>().having((stats) => stats.added, 'added', 2),
      ),
    );
  });

  test('diffStatsIn is null outside a repository', () async {
    final outside = Directory.systemTemp.createTempSync('fide_no_git_');
    addTearDown(() => outside.deleteSync(recursive: true));
    final file = path.join(outside.path, 'a.txt');
    File(file).writeAsStringSync('a\n');

    expect(await fileDiffStats(file), null);
  });

  test(
    'status lists a new folder file by file, without ignored ones',
    () async {
      File(path.join(repo.path, '.gitignore')).writeAsStringSync('build/\n');
      for (final file in ['pkg/lib/a.dart', 'pkg/.metadata', 'pkg/build/x.o']) {
        File(path.join(repo.path, file))
          ..createSync(recursive: true)
          ..writeAsStringSync('x\n');
      }

      final status = await statusReader.status(repo.path);

      expect(status.untracked.toSet(), {
        '.gitignore',
        'pkg/.metadata',
        'pkg/lib/a.dart',
      });
    },
  );

  test('diffAgainstHead pairs HEAD with the given text', () async {
    final diff = await diffs.diffAgainstHead(nestedFile, newText: 'buffer\n');

    expect((diff!.oldText, diff.newText), ('committed\n', 'buffer\n'));
  });

  test('diffAgainstHead reads the working copy, staged or not', () async {
    File(nestedFile).writeAsStringSync('staged\n');
    _git(repo.path, ['add', 'lib/main.dart']);
    File(nestedFile).writeAsStringSync('working\n');

    final diff = await diffs.diffAgainstHead(nestedFile);

    expect(diff!.newText, 'working\n');
  });

  test('diffAgainstHead is null outside a repository', () async {
    final outside = Directory.systemTemp.createTempSync('fide_no_git_');
    addTearDown(() => outside.deleteSync(recursive: true));
    final file = File(path.join(outside.path, 'a.txt'))..writeAsStringSync('a');

    expect(await diffs.diffAgainstHead(file.path), isNull);
  });

  group('a file moved without git', () {
    // Enough lines for git to find the file alike once edited
    final committed = [for (var i = 0; i < 10; i++) 'line $i\n'].join();
    late String moved;

    setUp(() {
      File(nestedFile).writeAsStringSync(committed);
      _git(repo.path, ['commit', '-q', '-am', 'longer']);
      moved = path.join(repo.path, 'lib', 'views', 'main.dart');
      Directory(path.dirname(moved)).createSync();
      File(nestedFile).renameSync(moved);
      File(moved).writeAsStringSync('line 10\n', mode: FileMode.append);
    });

    test('is one unstaged rename, the index left alone', () async {
      final status = await statusReader.status(repo.path);

      expect(status.unstaged, ['lib/views/main.dart']);
      expect(status.statusOf('lib/views/main.dart'), GitFileStatus.renamed);
      expect(status.unstagedMovedFrom, {
        'lib/views/main.dart': 'lib/main.dart',
      });
      expect(status.untracked, isEmpty);
      // Git itself still sees a deletion and an untracked folder
      final porcelain = Process.runSync('git', [
        'status',
        '--porcelain',
      ], workingDirectory: repo.path).stdout;
      expect(porcelain, ' D lib/main.dart\n?? lib/views/\n');
    });

    test('counts the lines it changed, staged or not', () async {
      final unstaged = (await counter.changeStats(
        repo.path,
        await statusReader.status(repo.path),
      )).unstaged['lib/views/main.dart']!;
      expect((unstaged.added, unstaged.removed), (1, 0));
      expect(unstaged.movedFrom, 'lib/main.dart');

      _git(repo.path, ['add', '-A']);
      final status = await statusReader.status(repo.path);
      expect(status.stagedMovedFrom, {'lib/views/main.dart': 'lib/main.dart'});
      final staged = (await counter.changeStats(
        repo.path,
        status,
      )).staged['lib/views/main.dart']!;
      expect((staged.added, staged.removed), (1, 0));
    });

    test('diffs against where it was in HEAD, staged or not', () async {
      expect(await diffs.headContent(moved), committed);
      expect(utf8.decode((await diffs.headBytes(moved))!), committed);
      expect((await fileDiffStats(moved))!.added, 1);

      _git(repo.path, ['add', '-A']);
      expect(await diffs.headContent(moved), committed);
      expect((await fileDiffStats(moved))!.removed, 0);
    });
  });

  group('GitDiffStats.parseNumstat', () {
    test('reads added and removed lines per path', () {
      final stats = GitDiffStats.parseNumstat(
        '3\t1\tlib/a.dart\n0\t2\tb.txt\n',
      );

      expect(stats.map((file, s) => MapEntry(file, (s.added, s.removed))), {
        'lib/a.dart': (3, 1),
        'b.txt': (0, 2),
      });
    });

    test('counts binary files as changed without lines', () {
      final stats = GitDiffStats.parseNumstat('-\t-\timage.png');

      expect(stats['image.png']!.isBinary, isTrue);
      expect(stats['image.png']!.hasChanges, isTrue);
      expect(stats['image.png']!.added, 0);
    });

    test('keeps tabs in paths and skips malformed lines', () {
      final stats = GitDiffStats.parseNumstat('1\t0\ta\tb\n\nnot numstat\n');

      expect(stats.keys, ['a\tb']);
    });

    test('keys a NUL-separated rename by its new path', () {
      final stats = GitDiffStats.parseNumstat(
        '1\t1\t\x00a.dart\x00lib/a.dart\x002\t0\tb.dart\x00',
        recordSeparator: '\x00',
      );

      expect(stats.keys, ['lib/a.dart', 'b.dart']);
      expect(stats['lib/a.dart']!.movedFrom, 'a.dart');
      expect(stats['lib/a.dart']!.added, 1);
      expect(stats['b.dart']!.movedFrom, isNull);
    });

    test('reads NUL-separated records with unquoted paths', () {
      final stats = GitDiffStats.parseNumstat(
        '1\t0\tsub/é.txt\x002\t1\ta\nb.txt\x00',
        recordSeparator: '\x00',
      );

      expect(stats.keys, ['sub/é.txt', 'a\nb.txt']);
    });
  });
}
