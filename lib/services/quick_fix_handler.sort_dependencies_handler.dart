part of 'quick_fix_handler.dart';

/// Runs [QuickFix.sortDependencies], sorting every `pubspec.yaml` of the
/// project with [PubspecSorter].
class SortDependenciesHandler implements QuickFixHandler {
  /// Creates the handler sorting with [_sorter].
  const SortDependenciesHandler(this._sorter);

  final PubspecSorter _sorter;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final changed = await _sorter.sortProject(
      request.projectPath,
      onFileStart: request.onFileStart,
    );
    if (changed.isEmpty) {
      return _nothingToDo(PackageStrings.dependenciesAlreadySorted);
    }
    request.onFilesDone?.call(changed, succeeded: true);
    return (
      summary: PackageStrings.sortedDependenciesInFiles(
        changed.length.count(AppStrings.fileNoun),
      ),
      changedFiles: changed,
    );
  }
}
