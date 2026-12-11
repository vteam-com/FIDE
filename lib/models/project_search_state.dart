import 'package:fide/models/search_options.dart';
import 'package:fide/models/search_result_node.dart';

/// What the Search tab shows: the last search of the open project, its
/// options and results, kept by `ProjectSearchController`.
class ProjectSearchState {
  /// No search yet.
  static const ProjectSearchState initial = ProjectSearchState();

  /// The text the last search looked for, empty before any search or after
  /// a clear: the text the shown results matched.
  final String query;

  /// How the search matches [query].
  final SearchOptions options;

  /// The matches of the last search as a folder tree; null without any.
  final SearchResultNode? tree;

  /// Every file holding a match, listed or past the results' limit: the
  /// files Replace All changes.
  final List<String> matchingFiles;

  /// Matches found past the results' limit, counted but not listed.
  final int unlistedCount;

  /// Why the last search failed; null when it didn't.
  final Object? error;

  /// Whether a search is running.
  final bool isSearching;

  /// Creates a state.
  const ProjectSearchState({
    this.query = '',
    this.options = SearchOptions.none,
    this.tree,
    this.matchingFiles = const [],
    this.unlistedCount = 0,
    this.error,
    this.isSearching = false,
  });

  /// This state's [options] with no result, error nor search running.
  ProjectSearchState cleared() => ProjectSearchState(options: options);
}
