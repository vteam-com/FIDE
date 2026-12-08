part of 'changelog.dart';

/// One release of a [Changelog]: its version and what it changed.
class ChangelogEntry {
  /// The release's version.
  final Version version;

  /// What the release changed, as the changelog writes it in Markdown.
  final String notes;

  /// Creates the entry of [version], changing [notes].
  const ChangelogEntry(this.version, this.notes);

  /// The entry as Markdown, under its version as a heading.
  String get markdown => '## $version\n\n$notes';
}
