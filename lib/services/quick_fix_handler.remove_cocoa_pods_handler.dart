part of 'quick_fix_handler.dart';

/// Runs [QuickFix.removeCocoaPods] once nothing needs CocoaPods and the
/// user confirms.
class RemoveCocoaPodsHandler implements QuickFixHandler {
  /// Creates the handler removing through [_migrator], finding the
  /// project's platforms with [_config].
  const RemoveCocoaPodsHandler(this._migrator, this._config);

  final ProjectConfigReader _config;

  final CocoaPodsMigrator _migrator;

  @override
  Future<QuickFixOutcome?> run(QuickFixRequest request) async {
    final migration = await _migrator.inspect(
      request.projectPath,
      _config.platforms(request.projectPath),
      (await request.metrics()).packagePlatformWarnings,
    );
    if (migration.podPlatforms.isEmpty) {
      return _nothingToDo(PackageStrings.cocoaPodsIsAlreadyGone);
    }
    if (!migration.canRemove) {
      return _nothingToDo(
        PackageStrings.cocoaPodsIsStillNeededIssues(
          migration.issues.map((issue) => issue.label).join(', '),
        ),
      );
    }
    final platforms = migration.podPlatforms
        .map((platform) => platform.displayName)
        .join(', ');
    if (!await request.confirm(
      PackageStrings.podDeintegrateRunsForPlatformsThen(platforms),
    )) {
      return null;
    }
    final changed = await _migrator.remove(migration);
    return (
      summary: PackageStrings.removedCocoaPodsFromPlatformsBuildTo(platforms),
      changedFiles: changed,
    );
  }
}
