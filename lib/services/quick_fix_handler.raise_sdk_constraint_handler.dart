part of 'quick_fix_handler.dart';

/// Runs [QuickFix.raiseSdkConstraint]: raises an app's SDK constraints to
/// what its locked packages need, then gets them, as the maintenance
/// service does.
class RaiseSdkConstraintHandler implements QuickFixHandler {
  /// Creates the handler raising the constraints of a project with
  /// [_raise].
  const RaiseSdkConstraintHandler(this._raise);

  /// Raises the constraints of the project at a path, returning those
  /// raised.
  final Future<List<SdkGap>> Function(String projectPath) _raise;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async {
    final raised = await _raise(request.projectPath);
    if (raised.isEmpty) {
      return _nothingToDo(QualityStrings.theSdkConstraintsAlreadyMatch);
    }
    return (
      summary: QualityStrings.raisedRaised(
        raised
            .map(
              (gap) => QualityStrings.gapNameToRaised(
                gap.name,
                SdkFloor.raised(gap),
              ),
            )
            .join(AppStrings.and),
      ),
      changedFiles: [ProjectPaths(request.projectPath).pubspec],
    );
  }
}
