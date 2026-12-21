part of 'quick_fix_handler.dart';

/// Runs [QuickFix.migrateToArb] once the user confirms the move.
class MigrateToArbHandler implements QuickFixHandler {
  /// Creates the handler migrating through [_migrator].
  const MigrateToArbHandler(this._migrator);

  final ArbMigrator _migrator;

  @override
  Future<QuickFixOutcome?> run(QuickFixRequest request) async {
    final sync = (await request.metrics()).localizationSync;
    if (sync == null || sync.isInSync) {
      return _nothingToDo(LocalizationStrings.alreadyMigratedToArb);
    }
    final moved = sync.handWrittenMembers;
    if (!await request.confirm(
      LocalizationStrings.migrateToArbQuestion(
        p.basename(sync.generatedFilePath),
        moved.isEmpty
            ? ''
            : LocalizationStrings.movedMoveToTheirOwnFile(moved.join(', ')),
      ),
    )) {
      return null;
    }
    final result = await _migrator.migrate(request.projectPath, sync);
    return (summary: result.summary, changedFiles: result.changedFiles);
  }
}
