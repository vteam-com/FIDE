import 'package:fcheck/fcheck.dart' as fcheck;

/// One hardcoded string value written in several places of a project, as
/// fCheck reports its hardcoded strings: the copies to name once, as a
/// constant, so they can't drift apart nor break the code when one is
/// mistyped.
///
/// Under evaluation in FIDE: plain Dart over fCheck's findings, so it can
/// move into fCheck as is.
class RepeatedString {
  /// Creates the group of [value]'s [places].
  const RepeatedString({required this.value, required this.places});

  /// Fewest places of a value for it to be repeated.
  static const int minPlaces = 2;

  /// Fewest characters of a value worth naming: shorter ones, such as a
  /// separator, read better as they are.
  static const int minLength = 2;

  /// Where the value is written, in file and line order.
  final List<fcheck.HardcodedStringIssue> places;

  /// The string's text.
  final String value;

  /// Files writing the value.
  int get fileCount => {for (final place in places) place.filePath}.length;

  /// Whether the code compares or looks the value up in one of its
  /// [places], making it a data id rather than text users read.
  bool get isData => places.any(
    (place) => place.site?.role == fcheck.HardcodedStringRole.data,
  );

  /// How much naming the value once helps: copies spread across files
  /// drift apart sooner than copies in one file.
  int get weight => places.length * fileCount;

  /// The values [metrics] finds written in [minPlaces] or more places,
  /// most [weight] first; for a project that localizes, only the data
  /// ids, as its text users read belongs in the ARB files.
  static List<RepeatedString> allIn(fcheck.ProjectMetrics metrics) {
    final placesByValue = <String, List<fcheck.HardcodedStringIssue>>{};
    for (final issue in metrics.hardcodedStringIssues) {
      // Only whole literals can become one constant
      final site = issue.site;
      if (site == null || site.interpolations.isNotEmpty) continue;
      final value = site.textParts.single;
      if (value.trim().length < minLength) continue;
      (placesByValue[value] ??= []).add(issue);
    }
    final repeated = [
      for (final MapEntry(key: value, value: places) in placesByValue.entries)
        if (places.length >= minPlaces)
          RepeatedString(value: value, places: _sorted(places)),
    ].where((group) => !metrics.usesLocalization || group.isData).toList();
    return repeated..sort(
      (a, b) => b.weight != a.weight
          ? b.weight - a.weight
          : a.value.compareTo(b.value),
    );
  }

  /// [places] in file and line order.
  static List<fcheck.HardcodedStringIssue> _sorted(
    List<fcheck.HardcodedStringIssue> places,
  ) => places
    ..sort(
      (a, b) => a.filePath != b.filePath
          ? a.filePath.compareTo(b.filePath)
          : a.lineNumber - b.lineNumber,
    );
}
