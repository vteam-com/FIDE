import 'package:fide/models/source_location.dart';

/// A place a [message] about a diagnostic points at, such as the first
/// definition of a name defined twice, which `dart analyze` prints under
/// the diagnostic.
class PrintedContext {
  /// Creates the context [message] at [location].
  const PrintedContext({required this.location, required this.message});

  /// Where it points: the file, by absolute path, line and column.
  final SourceLocation location;

  /// What it says of the place, such as `The first definition of this
  /// name.`
  final String message;
}
