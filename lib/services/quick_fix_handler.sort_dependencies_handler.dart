part of 'quick_fix_handler.dart';

/// Runs [QuickFix.sortDependencies], sorting every `pubspec.yaml` of the
/// project with [PubspecSorter].
class SortDependenciesHandler implements QuickFixHandler {
  /// Creates the handler.
  const SortDependenciesHandler();

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final changed = await PubspecSorter.sortProject(
      request.projectPath,
      onFileStart: request.onFileStart,
    );
    if (changed.isEmpty) return _nothingToDo('Dependencies already sorted');
    request.onFilesDone?.call(changed, succeeded: true);
    return (
      summary: 'Sorted dependencies in ${changed.length.count('file')}',
      changedFiles: changed,
    );
  }
}
