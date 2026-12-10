import 'package:fide/constants/constants.dart';
import 'package:fide/services/project_search_service.dart';

import 'disk_services.dart';

/// A [ProjectSearchService] answering each query with [answer], whatever
/// the folders searched.
class FakeProjectSearch extends ProjectSearchService {
  /// Creates a search answering each query with [answer].
  const FakeProjectSearch(this.answer) : super(reader: diskReader);

  /// The hits of a query.
  final Future<ProjectSearchHits> Function(String query) answer;

  @override
  Future<ProjectSearchHits> search(
    String directoryPath,
    String query, {
    bool caseSensitive = false,
    bool wholeWord = false,
    int limit = AppMetric.projectSearchMaxResults,
  }) => answer(query);

  @override
  Future<ProjectSearchHits> searchFolders(
    List<String> directories,
    String query, {
    bool caseSensitive = false,
    bool wholeWord = false,
    int limit = AppMetric.projectSearchMaxResults,
  }) => answer(query);
}
