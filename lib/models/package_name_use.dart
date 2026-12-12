import 'package:fide/models/source_location.dart';

/// A name a package exports that the project uses, and where.
class PackageNameUse {
  /// Creates the use of [name] at [places].
  const PackageNameUse(this.name, this.places);

  /// The name, such as a class or a function the package declares.
  final String name;

  /// Where the project uses it: absolute paths, in file then line order.
  final List<SourceLocation> places;
}
