part of 'quick_fix_handler.dart';

/// Runs [QuickFix.sortMembers] with fCheck's own sorter.
class SortMembersHandler implements QuickFixHandler {
  /// Creates the handler sorting through [_review].
  const SortMembersHandler(this._review);

  final CodeReview _review;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    if ((await request.metrics()).sourceSortIssues.isEmpty) {
      return _nothingToDo(QualityStrings.membersAlreadySorted);
    }
    final changed = await _review.sortMembers(request.projectPath);
    return (
      summary: QualityStrings.sortedMembersInFiles(
        changed.length.count(AppStrings.fileNoun),
      ),
      changedFiles: changed,
    );
  }
}
