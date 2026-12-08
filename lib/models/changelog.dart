import 'dart:convert';

import 'package:pub_semver/pub_semver.dart';

part 'changelog.changelog_entry.dart';

/// A package's `CHANGELOG.md` read as its releases: what each version
/// changed, in the file's order, the newest first as most packages write
/// it.
class Changelog {
  /// The releases the file names, in its order.
  final List<ChangelogEntry> entries;

  /// Creates a changelog of [entries].
  const Changelog(this.entries);

  /// A release heading: one to three `#`, then the version, alone or as
  /// `v1.2.0`, `[1.2.0]` or `[1.2.0](link)`, maybe followed by a date.
  static final RegExp _releaseHeading = RegExp(
    r'^#{1,3}\s+\[?v?(\d+\.\d+\.\d+[^\s\]\)]*)',
  );

  /// Reads [markdown], a `CHANGELOG.md`: each release heading starts an
  /// entry holding the lines up to the next; what comes before the first,
  /// such as a `# Changelog` title, is left out.
  factory Changelog.parse(String markdown) {
    final entries = <ChangelogEntry>[];
    Version? version;
    final notes = StringBuffer();
    void close() {
      if (version case final version?) {
        entries.add(ChangelogEntry(version, notes.toString().trim()));
      }
      notes.clear();
    }

    for (final line in const LineSplitter().convert(markdown)) {
      if (_versionOf(line) case final heading?) {
        close();
        version = heading;
      } else if (version != null) {
        notes.writeln(line);
      }
    }
    close();
    return Changelog(entries);
  }

  /// Whether the changelog names no release.
  bool get isEmpty => entries.isEmpty;

  /// The entries as Markdown, each under its version heading.
  String get markdown => entries.map((entry) => entry.markdown).join('\n\n');

  /// The releases after [from] up to [to] included, in the file's order:
  /// what upgrading from [from] to [to] brings.
  ///
  /// Throws a [FormatException] when [from] or [to] isn't a version.
  Changelog between(String from, String to) {
    final after = Version.parse(from);
    final upTo = Version.parse(to);
    return Changelog([
      for (final entry in entries)
        if (entry.version > after && entry.version <= upTo) entry,
    ]);
  }

  /// The version [line] heads, when it is a release heading.
  static Version? _versionOf(String line) {
    final match = _releaseHeading.firstMatch(line)?.group(1);
    if (match == null) return null;
    try {
      return Version.parse(match);
    } on FormatException {
      return null;
    }
  }
}
