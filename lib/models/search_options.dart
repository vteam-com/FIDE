import 'package:flutter/foundation.dart';

/// How a text search matches its query: whether it [matchCase]s, and
/// whether it matches [wholeWord]s only. One value passed together, in the
/// editor's find bar and the Search tab alike.
@immutable
class SearchOptions {
  /// Creates the options matching case when [matchCase] and whole words
  /// only when [wholeWord].
  const SearchOptions({this.matchCase = false, this.wholeWord = false});

  /// Case ignored, any part of a word matched: a search's default.
  static const SearchOptions none = SearchOptions();

  /// Whether letter case must match.
  final bool matchCase;

  /// Whether matches must not touch other word characters.
  final bool wholeWord;

  /// These options with [matchCase] or [wholeWord] changed.
  SearchOptions copyWith({bool? matchCase, bool? wholeWord}) => SearchOptions(
    matchCase: matchCase ?? this.matchCase,
    wholeWord: wholeWord ?? this.wholeWord,
  );

  @override
  int get hashCode => Object.hash(matchCase, wholeWord);

  @override
  bool operator ==(Object other) =>
      other is SearchOptions &&
      other.matchCase == matchCase &&
      other.wholeWord == wholeWord;
}
