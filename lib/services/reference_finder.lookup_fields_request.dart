part of 'reference_finder.dart';

/// Asks for the field each of [sites] fills, in one pass over the
/// analysis; see [ReferenceFinder.lookupFields].
class LookupFieldsRequest extends ReferenceRequest<List<LookupSiteField>> {
  /// Creates the request for the arguments at [sites].
  const LookupFieldsRequest(this.sites);

  /// The arguments to look up, in the order the answer follows.
  final List<LookupSite> sites;
}
