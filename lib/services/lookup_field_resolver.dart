import 'package:fide/models/lookup_field.dart';

/// Where a string argument starts: the file holding it, as an absolute
/// path, and its offset in that file's content.
typedef LookupSite = ({String filePath, int offset});

/// The field a [LookupSite]'s argument fills, or the message saying why
/// it fills none that can become a lookup function.
typedef LookupSiteField = ({LookupField? field, String? error});

/// Finds, through the resolved analysis of a project, the `String` field a
/// string argument fills, for it to become a lookup function.
abstract interface class LookupFieldResolver {
  /// The `String` field the argument starting at [offset] of [filePath]
  /// fills through a `this.` parameter, with every value passed to it and
  /// every read of it in the project, for it to become a lookup function.
  ///
  /// Throws, saying why, when the argument fills no such field, or the
  /// field is read where no `BuildContext` is or is assigned.
  Future<LookupField> lookupField({
    required String filePath,
    required int offset,
  });

  /// [lookupField] for each of [sites], in their order, answered in one
  /// request: the project is checked for changes once and a field filled
  /// at several sites is looked up once. Each answer holds the field, or
  /// the message saying why there is none.
  ///
  /// Throws when the analysis can't start or the project can't be read.
  Future<List<LookupSiteField>> lookupFields(List<LookupSite> sites);
}
