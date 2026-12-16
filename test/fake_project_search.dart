import 'package:fide/constants/constants.dart';
import 'package:fide/models/project_search_hits.dart';
import 'package:fide/models/search_options.dart';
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
    SearchOptions options = SearchOptions.none,
    int limit = AppMetric.projectSearchMaxResults,
    List<String> skipping = const [],
  }) => answer(query);

  @override
  Future<ProjectSearchHits> searchFolders(
    List<String> directories,
    String query, {
    SearchOptions options = SearchOptions.none,
    int limit = AppMetric.projectSearchMaxResults,
  }) => answer(query);
}
