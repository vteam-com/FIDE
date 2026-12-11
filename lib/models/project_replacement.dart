/// What a project-wide Replace All changes: the new text of each of the
/// [files] holding a match, by path, and how many matches it replaced in
/// [count].
class ProjectReplacement {
  /// Creates the replacement writing [files], [count] matches replaced.
  const ProjectReplacement({required this.files, required this.count});

  /// How many matches were replaced.
  final int count;

  /// The new text of each file changed, by path.
  final Map<String, String> files;
}
