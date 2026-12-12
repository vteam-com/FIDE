import 'package:fide/models/package_declaration.dart';
import 'package:fide/models/package_name_use.dart';

/// How much of a package the project uses: the files importing it, the
/// names of its libraries they use, and the share of its code those
/// names reach, which tells what replacing or rewriting it would take.
class PackageUsage {
  /// Creates the usage of [package].
  const PackageUsage({
    required this.package,
    required this.root,
    required this.files,
    required this.names,
    required this.exportedNames,
    required this.reached,
    required this.totalLines,
  });

  /// The package's name.
  final String package;

  /// The package's folder, holding its pubspec.yaml, as `pub get`
  /// resolved it.
  final String root;

  /// The project's files importing or exporting one of its libraries,
  /// absolute paths, sorted.
  final List<String> files;

  /// The names the project uses, sorted.
  final List<PackageNameUse> names;

  /// How many public names the libraries the project imports export.
  final int exportedNames;

  /// The declarations [names] reach in the package, in file then line
  /// order.
  final List<PackageDeclaration> reached;

  /// The lines of every Dart file of the package's `lib` folder.
  final int totalLines;

  /// The lines of the declarations [names] reach.
  int get reachedLines =>
      reached.fold(0, (sum, declaration) => sum + declaration.lines);

  /// Whether no file of the project imports the package.
  bool get isUnused => files.isEmpty;
}
