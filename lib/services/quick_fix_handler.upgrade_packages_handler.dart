part of 'quick_fix_handler.dart';

/// Runs [QuickFix.upgradePackages] once the user confirms the upgrade,
/// through the upgrade the Packages view runs one package at a time, so
/// the view checks the packages again after it.
class UpgradePackagesHandler implements QuickFixHandler {
  /// Creates the handler upgrading the open project with [_upgrade].
  const UpgradePackagesHandler(this._upgrade);

  /// Upgrades the open project's packages; null without a project,
  /// which the fix tells as nothing to do.
  final Future<ActionOutcome?> Function() _upgrade;

  @override
  Future<QuickFixOutcome?> run(QuickFixRequest request) async {
    if (!await request.confirm(AppStrings.everyDependencyConstraintInPubspec)) {
      return null;
    }
    final outcome = await _upgrade();
    if (outcome == null) return _nothingToDo(AppStrings.noProjectIsOpen);
    return switch (outcome.tone) {
      StatusTone.success => (
        summary: outcome.message,
        changedFiles: [ProjectPaths(request.projectPath).pubspec],
      ),
      StatusTone.error => throw Exception(outcome.message),
      _ => _nothingToDo(outcome.message),
    };
  }
}
