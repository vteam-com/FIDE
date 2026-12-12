/// What inlining a package into the project writes: its code the project
/// reaches, copied into a folder of `lib` with its license, and the
/// project's files pointed at the copy.
class PackageInlinePlan {
  /// Creates the plan inlining [package] into [folder].
  const PackageInlinePlan({
    required this.package,
    required this.folder,
    required this.copies,
    required this.edited,
    required this.license,
    required this.lines,
    required this.header,
  });

  /// The package inlined.
  final String package;

  /// The folder the copy goes in, absolute.
  final String folder;

  /// The Dart files of the copy, their content by absolute path.
  final Map<String, String> copies;

  /// The project's files importing the package, pointed at the copy,
  /// their content by absolute path.
  final Map<String, String> edited;

  /// The package's license file, its content by its absolute path in
  /// [folder].
  final MapEntry<String, String> license;

  /// How many lines of the package's code the copy holds.
  final int lines;

  /// The comment heading each Dart file of the copy, saying where it came
  /// from and under which license, as its notice requires.
  final String header;

  /// Every Dart file the plan writes, their content by absolute path.
  Map<String, String> get dartFiles => {...copies, ...edited};
}
