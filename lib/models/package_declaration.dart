import 'package:fide/models/source_location.dart';

/// A top-level declaration of a package that the names the project uses
/// reach, directly or through others of the package.
class PackageDeclaration {
  /// Creates the declaration of [name] at [location], [lines] long.
  const PackageDeclaration(this.name, this.location, this.lines);

  /// The name it declares.
  final String name;

  /// Where it is in the package's files: an absolute path.
  final SourceLocation location;

  /// How many lines it spans, its documentation included.
  final int lines;
}
