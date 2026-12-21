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
    if (!await request.confirm(PackageStrings.upgradePackagesConfirm)) {
      return null;
    }
    return _pubspecOutcome(request, await _upgrade());
  }
}
