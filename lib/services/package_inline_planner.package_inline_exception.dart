part of 'package_inline_planner.dart';

/// Thrown when a package can't be inlined, saying why.
class PackageInlineException implements Exception {
  /// Creates the exception saying [message].
  const PackageInlineException(this.message);

  /// Why the package can't be inlined.
  final String message;

  @override
  String toString() => message;
}
