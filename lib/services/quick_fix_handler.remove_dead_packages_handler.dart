part of 'quick_fix_handler.dart';

/// Runs [QuickFix.removeDeadPackages] through the removal the Packages
/// tab runs one package at a time, which finds the dead packages again,
/// removes those code may (plugins left to the user), then checks the
/// packages again; pressing the fix under the issue is the confirmation.
class RemoveDeadPackagesHandler implements QuickFixHandler {
  /// Creates the handler removing the open project's dead packages with
  /// [_remove].
  const RemoveDeadPackagesHandler(this._remove);

  /// Removes the open project's dead packages; null without a project,
  /// which the fix tells as nothing to do.
  final Future<ActionOutcome?> Function() _remove;

  @override
  Future<QuickFixOutcome> run(QuickFixRequest request) async =>
      _pubspecOutcome(request, await _remove());
}
