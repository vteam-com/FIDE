/// Checks that new contents of a project's Dart files compile no worse
/// than the files do now, as the fixes made by code need before writing.
abstract interface class CompileChecker {
  /// Throws, saying what breaks, when [contents] would give any of their
  /// files more compile errors than it has now; [action] names the change,
  /// such as `Renaming`. Nothing is written.
  Future<void> checkCompiles(Map<String, String> contents, String action);
}
