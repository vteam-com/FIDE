import 'package:fide/models/search_result.dart';

/// The matches of a project search: the first [results] found, up to the
/// search's limit, the [files] holding a match, and how many matches
/// there are in [total], shown or not.
class ProjectSearchHits {
  /// Creates the hits listing [results], found in [files], of [total].
  const ProjectSearchHits({
    required this.results,
    required this.files,
    required this.total,
  });

  /// No match at all.
  static const ProjectSearchHits none = ProjectSearchHits(
    results: [],
    files: [],
    total: 0,
  );

  /// Every file holding a match, listed or not.
  final List<String> files;

  /// The matches listed, at most the search's limit.
  final List<SearchResult> results;

  /// How many matches there are, listed or only counted.
  final int total;

  /// How many matches are counted but not listed.
  int get unlisted => total - results.length;
}
