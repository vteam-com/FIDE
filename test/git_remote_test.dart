import 'package:fide/models/git_remote.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GitRemote.parse', () {
    test('reads the home page of every kind of clone URL', () {
      for (final url in [
        'git@github.com:owner/repo.git',
        'https://github.com/owner/repo.git',
        'https://user@github.com/owner/repo',
        'ssh://git@github.com:22/owner/repo.git/',
      ]) {
        final remote = GitRemote.parse(url);
        expect(remote?.webUrl, 'https://github.com/owner/repo', reason: url);
        expect(remote?.siteName, 'GitHub', reason: url);
      }
    });

    test('rejects a local folder', () {
      expect(GitRemote.parse('/Users/me/repo.git'), isNull);
      expect(GitRemote.parse('origin'), isNull);
    });
  });

  test('links a commit the way its site does', () {
    expect(
      GitRemote.parse('git@github.com:o/r.git')!.commitUrl('abc'),
      'https://github.com/o/r/commit/abc',
    );
    final gitLab = GitRemote.parse('https://gitlab.example.com/o/r.git')!;
    expect(gitLab.siteName, 'GitLab');
    expect(
      gitLab.commitUrl('abc'),
      'https://gitlab.example.com/o/r/-/commit/abc',
    );
    expect(
      GitRemote.parse('git@bitbucket.org:o/r.git')!.commitUrl('abc'),
      'https://bitbucket.org/o/r/commits/abc',
    );
    final other = GitRemote.parse('https://git.example.org/o/r')!;
    expect(other.siteName, 'git.example.org');
  });
}
