import 'package:fide/models/git_commit.dart';
import 'package:fide/models/git_file_status.dart';
import 'package:fide/models/git_status.dart';
import 'package:fide/models/git_sync_counts.dart';
import 'package:fide/services/git_porcelain.dart';
import 'package:fide/services/git_runner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GitPorcelain.parseStatus', () {
    test('reads codes and paths, renames at their new path', () {
      final entries = GitPorcelain.parseStatus(
        'M  lib/a.dart\n M lib/b.dart\n?? new/\nR  old.txt -> new.txt\n\nx\n',
      );

      expect(entries, [
        (code: 'M ', path: 'lib/a.dart', movedFrom: null),
        (code: ' M', path: 'lib/b.dart', movedFrom: null),
        (code: '??', path: 'new/', movedFrom: null),
        (code: 'R ', path: 'new.txt', movedFrom: 'old.txt'),
      ]);
    });
  });

  group('GitPorcelain.classify', () {
    test('files entries by their staged and unstaged letters', () {
      final status = GitStatus(staged: [], unstaged: [], untracked: []);

      GitPorcelain.classify('A ', 'added.txt', status);
      GitPorcelain.classify(' D', 'gone.txt', status);
      GitPorcelain.classify('MM', 'both.txt', status);
      GitPorcelain.classify('??', 'new.txt', status);

      expect(status.staged, ['added.txt', 'both.txt']);
      expect(status.unstaged, ['gone.txt', 'both.txt']);
      expect(status.untracked, ['new.txt']);
      expect(status.stagedKinds['added.txt'], GitFileStatus.added);
      expect(status.unstagedKinds['gone.txt'], GitFileStatus.deleted);
      expect(status.unstagedKinds['both.txt'], GitFileStatus.modified);
    });

    test('files a rename with where it moved from, on its side', () {
      final status = GitStatus(staged: [], unstaged: [], untracked: []);

      GitPorcelain.classify('RM', 'lib/b.dart', status, movedFrom: 'a.dart');

      expect(status.stagedKinds['lib/b.dart'], GitFileStatus.renamed);
      expect(status.stagedMovedFrom, {'lib/b.dart': 'a.dart'});
      expect(status.unstagedKinds['lib/b.dart'], GitFileStatus.modified);
      expect(status.unstagedMovedFrom, isEmpty);
    });

    test('kindOf treats anything but A, D, R, C and U as modified', () {
      expect(GitPorcelain.kindOf('A'), GitFileStatus.added);
      expect(GitPorcelain.kindOf('D'), GitFileStatus.deleted);
      expect(GitPorcelain.kindOf('R'), GitFileStatus.renamed);
      expect(GitPorcelain.kindOf('C'), GitFileStatus.copied);
      expect(GitPorcelain.kindOf('U'), GitFileStatus.updated);
      expect(GitPorcelain.kindOf('M'), GitFileStatus.modified);
      expect(GitPorcelain.kindOf('T'), GitFileStatus.modified);
    });

    for (final code in ['DD', 'AU', 'UD', 'UA', 'DU', 'AA', 'UU']) {
      test('files the unmerged pair $code once, as a conflict', () {
        final status = GitStatus(staged: [], unstaged: [], untracked: []);

        GitPorcelain.classify(code, 'lib/a.dart', status);

        expect(GitPorcelain.isConflict(code), isTrue);
        expect(status.conflicted, ['lib/a.dart']);
        expect(status.staged, isEmpty);
        expect(status.unstaged, isEmpty);
        expect(status.hasConflicts, isTrue);
        expect(status.hasChanges, isTrue);
        expect(status.changedFileCount, 1);
        expect(status.statusOf('lib/a.dart'), GitFileStatus.updated);
      });
    }

    test('reads A, D and M pairs that are no conflict as changes', () {
      final status = GitStatus(staged: [], unstaged: [], untracked: []);

      for (final code in ['AM', 'AD', 'MD', 'DM']) {
        expect(GitPorcelain.isConflict(code), isFalse);
      }
      GitPorcelain.classify('AD', 'a.dart', status);

      expect(status.conflicted, isEmpty);
      expect(status.hasConflicts, isFalse);
      expect(status.stagedKinds['a.dart'], GitFileStatus.added);
      expect(status.unstagedKinds['a.dart'], GitFileStatus.deleted);
    });

    test('files a copy with where it came from', () {
      final entries = GitPorcelain.parseStatus('C  a.dart -> b.dart\n');
      final status = GitStatus(staged: [], unstaged: [], untracked: []);

      GitPorcelain.classify(
        entries.single.code,
        entries.single.path,
        status,
        movedFrom: entries.single.movedFrom,
      );

      expect(status.staged, ['b.dart']);
      expect(status.stagedKinds['b.dart'], GitFileStatus.copied);
      expect(status.stagedMovedFrom, {'b.dart': 'a.dart'});
      expect(status.statusOf('b.dart'), GitFileStatus.copied);
    });
  });

  group('GitStatus moves', () {
    GitStatus movedStatus() {
      final status = GitStatus(staged: [], unstaged: [], untracked: []);
      GitPorcelain.classify(' D', 'a.dart', status);
      GitPorcelain.classify(' M', 'c.dart', status);
      GitPorcelain.classify('??', 'lib/a.dart', status);
      GitPorcelain.classify('??', 'other.dart', status);
      return status;
    }

    test('addMove makes a deletion and an untracked file one rename', () {
      final status = movedStatus();

      expect(status.mayHaveMoves, isTrue);
      status.addMove('a.dart', 'lib/a.dart');

      expect(status.unstaged, ['lib/a.dart', 'c.dart']);
      expect(status.unstagedKinds, {
        'lib/a.dart': GitFileStatus.renamed,
        'c.dart': GitFileStatus.modified,
      });
      expect(status.unstagedMovedFrom, {'lib/a.dart': 'a.dart'});
      expect(status.untracked, ['other.dart']);
      expect(status.statusOf('lib/a.dart'), GitFileStatus.renamed);
      expect(status.mayHaveMoves, isFalse);
    });

    test('addMove after a lookup tells the moved files anew', () {
      final status = movedStatus();
      expect(status.statusOf('lib/a.dart'), GitFileStatus.untracked);
      final count = status.changedFileCount;

      status.addMove('a.dart', 'lib/a.dart');

      expect(status.statusOf('lib/a.dart'), GitFileStatus.renamed);
      expect(status.statusOf('a.dart'), GitFileStatus.clean);
      expect(status.changedFileCount, count - 1);
    });

    test('addMove pairs only a deletion with an untracked file', () {
      final status = movedStatus()
        ..addMove('c.dart', 'other.dart')
        ..addMove('a.dart', 'c.dart');

      expect(status.unstaged, ['a.dart', 'c.dart']);
      expect(status.untracked, ['lib/a.dart', 'other.dart']);
      expect(status.unstagedMovedFrom, isEmpty);
    });

    test('headPathOf follows an unstaged move, then a staged one', () {
      final status = GitStatus(staged: [], unstaged: [], untracked: []);
      GitPorcelain.classify('RD', 'b.dart', status, movedFrom: 'a.dart');
      GitPorcelain.classify('??', 'c.dart', status);
      status.addMove('b.dart', 'c.dart');

      expect(status.headPathOf('c.dart'), 'a.dart');
      expect(status.headPathOf('b.dart'), 'a.dart');
      expect(status.headPathOf('a.dart'), isNull);
    });
  });

  group('GitCommit.authorInitials', () {
    String initialsOf(String author) => GitCommit(
      hash: 'abc',
      author: author,
      message: 'subject',
      date: DateTime(2026),
    ).authorInitials;

    test('takes the first and last words, or two letters of one', () {
      expect(initialsOf('Jean Pierre Duplessis'), 'JD');
      expect(initialsOf('jp'), 'JP');
      expect(initialsOf('j'), 'J');
      expect(initialsOf('github-actions[bot]'), 'GA');
      expect(initialsOf('first.last'), 'FL');
      expect(initialsOf(''), '');
    });
  });

  test('GitPorcelain.parseNameStatus keys renames by their new path', () {
    expect(
      GitPorcelain.parseNameStatus(
        'M\x00a.dart\x00R092\x00old.dart\x00new.dart\x00A\x00b.dart\x00'
        'D\x00c.dart\x00',
      ),
      {
        'a.dart': GitFileStatus.modified,
        'new.dart': GitFileStatus.renamed,
        'b.dart': GitFileStatus.added,
        'c.dart': GitFileStatus.deleted,
      },
    );
  });

  group('GitPorcelain.parseCommit', () {
    test('reads the hash, date, author and tabbed subject, flagging '
        'unpushed', () {
      final commit = GitPorcelain.parseCommit(
        'abc\t1700000000\tJP Duplessis\tone\ttwo',
        {'abc'},
      );

      expect(commit!.hash, 'abc');
      expect(commit.author, 'JP Duplessis');
      expect(commit.authorInitials, 'JD');
      expect(commit.message, 'one\ttwo');
      expect(
        commit.date,
        DateTime.fromMillisecondsSinceEpoch(
          1700000000 * Duration.millisecondsPerSecond,
        ),
      );
      expect(commit.isUnpushed, isTrue);
    });

    test('rejects lines of another shape', () {
      expect(GitPorcelain.parseCommit('abc\tsubject', {}), isNull);
      expect(GitPorcelain.parseCommit('abc\tsoon\tme\tsubject', {}), isNull);
    });
  });

  test('parseSyncCounts reads ahead and behind, zero without both', () {
    expect(
      GitPorcelain.parseSyncCounts('2\t1\n'),
      const GitSyncCounts(ahead: 2, behind: 1),
    );
    expect(GitPorcelain.parseSyncCounts(null), GitSyncCounts.none);
    expect(GitPorcelain.parseSyncCounts('3'), GitSyncCounts.none);
  });

  test('parseVersion picks the version number out of git --version', () {
    expect(
      GitPorcelain.parseVersion('git version 2.39.3 (Apple Git-145)'),
      '2.39.3',
    );
    expect(GitPorcelain.parseVersion('weird'), isNull);
  });

  group('GitException', () {
    test('reads as what git said, else as the command that failed', () {
      expect(
        const GitException('git push', ' rejected \n').toString(),
        'rejected',
      );
      expect(const GitException('git push').toString(), 'git push');
    });
  });
}
