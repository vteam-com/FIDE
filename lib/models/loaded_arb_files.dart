import 'package:fide/models/localization_data.dart';

/// The ARB files of a folder, split into the [valid] ones, parsed, and
/// the paths of the [malformed] ones, which are no JSON object.
class LoadedArbFiles {
  /// Creates the split of [valid] and [malformed] files.
  const LoadedArbFiles({required this.valid, required this.malformed});

  /// Paths of the files that could not be parsed.
  final List<String> malformed;

  /// The files parsed.
  final List<ArbFile> valid;
}
