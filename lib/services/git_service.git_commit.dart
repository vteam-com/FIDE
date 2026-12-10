part of 'git_service.dart';

/// One commit of the log: who made it, when, and its subject.
class GitCommit {
  /// Creates the commit [hash] by [author] on [date].
  GitCommit({
    required this.hash,
    required this.author,
    required this.message,
    required this.date,
    this.isUnpushed = false,
  });

  /// Suffix GitHub gives its bots' names (`github-actions[bot]`), left out
  /// of the initials.
  static const String _botSuffix = '[bot]';

  /// Letters taken from a one-word name, as two read better than one.
  static const int _singleWordInitials = 2;

  /// Full hash of the commit.
  final String hash;

  /// Author's name, as Git records it.
  final String author;

  /// Subject: the first line of the commit message.
  final String message;

  /// When the commit was made (committer date).
  final DateTime date;

  /// Whether the commit is still only local: the upstream branch lacks it.
  final bool isUnpushed;

  /// The [author]'s initials, upper case: the first letters of the first
  /// and last words (`JP Duplessis` → `JD`), the first two letters of a
  /// one-word name (`jp` → `JP`); empty when the name is.
  String get authorInitials {
    final words = author
        .replaceAll(_botSuffix, '')
        .split(RegExp(r'[\s._-]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';
    final initials = words.length == 1
        ? words.single.substring(
            0,
            min(_singleWordInitials, words.single.length),
          )
        : words.first[0] + words.last[0];
    return initials.toUpperCase();
  }
}
