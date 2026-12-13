import 'package:fide/models/code_declaration.dart';

/// A [declaration] of the project's Dart file at [path].
class SourceDeclaration {
  /// Creates the [declaration] made in the file at [path].
  const SourceDeclaration(this.path, this.declaration);

  /// The file declaring it, relative to the project root.
  final String path;

  /// What it declares, and where in [path].
  final CodeDeclaration declaration;
}
