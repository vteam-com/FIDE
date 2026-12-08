/// Whether `ProjectInfoController` is measuring the open project; the
/// metrics themselves are the project's `ProjectMetrics`.
class ProjectInfoState {
  /// Nothing running yet.
  static const ProjectInfoState initial = ProjectInfoState();

  /// Whether the project is being analyzed.
  final bool isAnalyzing;

  /// Creates a state.
  const ProjectInfoState({this.isAnalyzing = false});

  /// Returns a copy with the given fields replaced.
  ProjectInfoState copyWith({bool? isAnalyzing}) =>
      ProjectInfoState(isAnalyzing: isAnalyzing ?? this.isAnalyzing);
}
